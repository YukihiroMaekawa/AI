# frozen_string_literal: true

# AIアシスタント照会チャット画面。会話履歴・能動通知・質問サジェストと、
# AIが提案した操作の確認実行を扱う。回答生成は AiAssistant::Responder
# （Gemini function calling。操作は提案までで、実行は確認ダイアログの承認後）。
# APIキー（GEMINI_API_KEY）未設定の環境では無効表示とし、送信も受け付けない。
# 質問は回答生成の前に保存し、失敗しても履歴が壊れないようにする。
# 送信はIPアドレスごとに毎分 RATE_LIMIT_PER_MINUTE 回まで
# （回答生成が同期実行でスレッドを占有するため。超過時は保存せずエラー表示）。
class AiAssistantController < ApplicationController
  HISTORY_LIMIT = 30
  QUESTION_LIMIT = 2_000
  # 1回の回答生成で最大5往復のGemini呼び出しが起きるため、無料枠と
  # スレッド占有を考えて控えめにする（通常の手入力ではまず達しない）
  RATE_LIMIT_PER_MINUTE = 10
  RATE_LIMIT_KEY_PREFIX = "ai_assistant_rate_limit"

  def index
    conversations = AiConversation.recent.limit(HISTORY_LIMIT).to_a
    conversation = selected_conversation(conversations)
    render inertia: "ai_assistant/index", props: {
      enabled: AiAssistant::GeminiClient.enabled?,
      model: AiAssistant::GeminiClient.model,
      conversations: conversations.map { |entry| serialize_conversation(entry) },
      conversation: conversation && serialize_conversation(conversation),
      messages: conversation ? conversation.ai_messages.includes(:ai_operation_proposals)
                                           .map { |message| serialize_message(message) } : [],
      alerts: AiAssistant::Alerts.call,
      suggestions: AiAssistant::Suggestions.call
    }
  end

  # 新規会話（最初の質問つき）
  def create
    return redirect_disabled unless AiAssistant::GeminiClient.enabled?

    question = normalized_question
    return redirect_blank_question if question.blank?
    if (retry_after = rate_limit_retry_after)
      return redirect_rate_limited(retry_after)
    end

    conversation = AiConversation.create!(title: AiConversation.title_from(question))
    answer(conversation, question)
    redirect_to ai_assistant_path(conversation_id: conversation.id)
  end

  # 既存会話への続きの質問
  def ask
    return redirect_disabled unless AiAssistant::GeminiClient.enabled?

    conversation = AiConversation.find(params[:id])
    question = normalized_question
    if question.blank?
      return redirect_to ai_assistant_path(conversation_id: conversation.id),
                         inertia: { errors: { question: "質問を入力してください" } }
    end
    if (retry_after = rate_limit_retry_after)
      return redirect_rate_limited(retry_after, conversation_id: conversation.id)
    end

    answer(conversation, question)
    redirect_to ai_assistant_path(conversation_id: conversation.id)
  end

  def destroy
    AiConversation.find(params[:id]).destroy!
    redirect_to ai_assistant_path, notice: "会話を削除しました"
  end

  # AIが提案した操作を、ユーザーの確認（ダイアログ承認）後に実行する。
  # 実行時点でも状態を再検証し、監査ログに残す（変更行＋リクエスト行）。
  def execute_operation
    proposal = AiOperationProposal.find(params[:id])
    AiAssistant::OperationExecutor.new(proposal).call
    redirect_back_to_conversation(proposal, notice: proposal.result_message)
  rescue AiAssistant::OperationExecutor::InvalidOperation => e
    redirect_back_to_conversation(proposal, alert: e.message)
  end

  def reject_operation
    proposal = AiOperationProposal.find(params[:id])
    if proposal.pending?
      proposal.update!(status: "rejected", result_message: "提案を却下しました")
    end
    redirect_back_to_conversation(proposal, notice: "提案を却下しました")
  end

  private

  # 質問を保存して回答を生成し、回答（または失敗理由）を保存する
  def answer(conversation, question)
    conversation.ai_messages.create!(role: "user", body: question)
    result = AiAssistant::Responder.new.call(conversation)
    message = conversation.ai_messages.create!(
      role: "assistant", body: result[:body], tool_names: result[:tool_names],
      attachments: result[:attachments] || {}
    )
    Array(result[:proposals]).each do |proposal|
      message.ai_operation_proposals.create!(
        kind: proposal[:kind] || proposal["kind"],
        order_number: proposal[:order_number] || proposal["order_number"],
        warehouse_code: proposal[:warehouse_code] || proposal["warehouse_code"],
        summary: proposal[:summary] || proposal["summary"]
      )
    end
  rescue AiAssistant::GeminiClient::Error => e
    conversation.ai_messages.create!(
      role: "assistant",
      body: "回答を生成できませんでした。",
      error_message: e.message
    )
  ensure
    conversation.touch
  end

  def normalized_question
    params[:question].to_s.strip.truncate(QUESTION_LIMIT, omission: "")
  end

  def redirect_disabled
    redirect_to ai_assistant_path,
                inertia: { errors: { question: "GEMINI_API_KEY が未設定のため利用できません" } }
  end

  def redirect_blank_question
    redirect_to ai_assistant_path,
                inertia: { errors: { question: "質問を入力してください" } }
  end

  # 超過していれば再送可能までの秒数、していなければ nil。
  # 認証がないためIPアドレスで数える（監査ログの「誰が」と同じ区別）。
  # Redis 障害時は ApiRateLimiter が fail-open で通す
  def rate_limit_retry_after
    result = ApiRateLimiter.check(request.remote_ip,
                                  limit: RATE_LIMIT_PER_MINUTE,
                                  key_prefix: RATE_LIMIT_KEY_PREFIX)
    result.allowed? ? nil : result.retry_after
  end

  # 超過時は質問を履歴に保存しない（未設定・空質問と同じ送信前チェック）
  def redirect_rate_limited(retry_after, conversation_id: nil)
    redirect_to ai_assistant_path(conversation_id: conversation_id),
                inertia: { errors: { question:
                  "質問の送信が多すぎます。#{retry_after}秒ほど待ってから再度お試しください" } }
  end

  def selected_conversation(conversations)
    return conversations.first if params[:conversation_id].blank?

    conversations.find { |entry| entry.id == params[:conversation_id].to_i } ||
      AiConversation.find_by(id: params[:conversation_id])
  end

  def serialize_conversation(conversation)
    {
      id: conversation.id,
      title: conversation.title,
      updated_at: conversation.updated_at.iso8601
    }
  end

  def serialize_message(message)
    {
      id: message.id,
      role: message.role,
      body: message.body,
      error_message: message.error_message,
      tool_names: message.tool_names,
      attachments: message.attachments,
      proposals: message.ai_operation_proposals.map { |proposal| serialize_proposal(proposal) },
      created_at: message.created_at.iso8601
    }
  end

  def serialize_proposal(proposal)
    {
      id: proposal.id,
      kind_label: proposal.kind_label,
      summary: proposal.summary,
      status: proposal.status,
      status_label: proposal.status_label,
      pending: proposal.pending?,
      result_message: proposal.result_message
    }
  end

  def redirect_back_to_conversation(proposal, notice: nil, alert: nil)
    conversation_id = proposal.ai_message.ai_conversation_id
    redirect_to ai_assistant_path(conversation_id: conversation_id),
                notice: notice, alert: alert
  end
end
