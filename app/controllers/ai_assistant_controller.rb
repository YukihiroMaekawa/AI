# frozen_string_literal: true

# AIアシスタント照会チャット画面。会話履歴・能動通知・質問サジェストと、
# AIが提案した操作の確認実行を扱う。回答生成は AiAssistant::Responder
# （Gemini function calling。操作は提案までで、実行は確認ダイアログの承認後）。
# APIキー（GEMINI_API_KEY）未設定の環境では無効表示とし、送信も受け付けない。
# 質問は回答生成の前に保存し、失敗しても履歴が壊れないようにする。
# 会話はユーザー所有で、本人の会話だけ扱える。照会ツール・操作提案・
# 能動通知・サジェストは画面権限で出し分ける（権限迂回を防ぐ）。
# 送信はユーザーごとに毎分 RATE_LIMIT_PER_MINUTE 回まで
# （回答生成が同期実行でスレッドを占有するため。超過時は保存せずエラー表示）。
class AiAssistantController < ApplicationController
  HISTORY_LIMIT = 30
  QUESTION_LIMIT = 2_000
  # 1回の回答生成で最大5往復のGemini呼び出しが起きるため、無料枠と
  # スレッド占有を考えて控えめにする（通常の手入力ではまず達しない）
  RATE_LIMIT_PER_MINUTE = 10
  RATE_LIMIT_KEY_PREFIX = "ai_assistant_rate_limit"

  def index
    conversations = current_user.ai_conversations.recent.limit(HISTORY_LIMIT).to_a
    conversation = selected_conversation(conversations)
    render inertia: "ai_assistant/index", props: {
      enabled: AiAssistant::GeminiClient.enabled?,
      model: AiAssistant::GeminiClient.model,
      conversations: conversations.map { |entry| AiConversationSerializer.new(entry).base },
      conversation: conversation && AiConversationSerializer.new(conversation).base,
      messages: conversation ? conversation.ai_messages.includes(:ai_operation_proposals)
                                           .map { |message| AiMessageSerializer.new(message).base } : [],
      alerts: AiAssistant::Alerts.call(current_user),
      anomalies: anomaly_props,
      suggestions: AiAssistant::Suggestions.call(current_user)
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

    conversation = current_user.ai_conversations.create!(title: AiConversation.title_from(question))
    AiAssistant::AnswerRecorder.call(conversation, question, user: current_user)
    redirect_to ai_assistant_path(conversation_id: conversation.id)
  end

  # 既存会話への続きの質問
  def ask
    conversation = current_user.ai_conversations.find(params[:id])
    return redirect_disabled unless AiAssistant::GeminiClient.enabled?

    question = normalized_question
    if question.blank?
      return redirect_to ai_assistant_path(conversation_id: conversation.id),
                         inertia: { errors: { question: "質問を入力してください" } }
    end
    if (retry_after = rate_limit_retry_after)
      return redirect_rate_limited(retry_after, conversation_id: conversation.id)
    end

    AiAssistant::AnswerRecorder.call(conversation, question, user: current_user)
    redirect_to ai_assistant_path(conversation_id: conversation.id)
  end

  def destroy
    current_user.ai_conversations.find(params[:id]).destroy!
    redirect_to ai_assistant_path, notice: "会話を削除しました"
  end

  # AIが提案した操作を、ユーザーの確認（ダイアログ承認）後に実行する。
  # 実行時点でも状態を再検証し、監査ログに残す（変更行＋リクエスト行）。
  def execute_operation
    proposal = own_proposal
    AiAssistant::OperationExecutor.new(proposal, user: current_user).call
    redirect_back_to_conversation(proposal, notice: proposal.result_message)
  rescue AiAssistant::OperationExecutor::InvalidOperation => e
    redirect_back_to_conversation(proposal, alert: e.message)
  end

  # 却下も実行と同じ提案行ロックで状態を再確認する。既に処理済みの
  # 提案は上書きせず、その旨を伝える。
  def reject_operation
    proposal = own_proposal
    return redirect_back_to_conversation(proposal, alert: "この提案は既に処理されています") unless proposal.reject!

    redirect_back_to_conversation(proposal, notice: "提案を却下しました")
  end

  # 検知された異常について、原因候補の説明を生成して保存する。
  # 同じ種類・同じ検知日の説明があれば再生成せずそれを表示する。
  def explain_anomaly
    return redirect_disabled unless AiAssistant::GeminiClient.enabled?

    AiAssistant::AnomalyExplainer.call(kind: params[:kind], user: current_user)
    redirect_to ai_assistant_path, notice: "異常の原因候補を生成しました"
  rescue AiAssistant::AnomalyExplainer::NotDetected,
         AiAssistant::GeminiClient::Error => e
    redirect_to ai_assistant_path, alert: e.message
  end

  private

  # 検知中の異常と、本日生成済みの説明。説明の生成可否
  # （キー設定と追加権限）はサーバー側で決めて渡す
  def anomaly_props
    explanations = AiAnomalyExplanation.where(detected_on: Time.zone.today)
                                       .index_by(&:kind)
    AiAssistant::AnomalyDetector.call(user: current_user).map do |anomaly|
      explanation = explanations[anomaly[:kind]]
      anomaly.merge(
        explanation: explanation&.explanation,
        explanation_generated_at: explanation&.generated_at&.iso8601,
        can_explain: AiAssistant::GeminiClient.enabled? &&
                     current_user.can?("ai_assistant", "create")
      )
    end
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
  # ログイン中のユーザー単位で数える。
  # Redis 障害時は ApiRateLimiter が fail-open で通す
  def rate_limit_retry_after
    result = ApiRateLimiter.check(current_user.id,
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

  # 自分の会話だけ選べる（他人の会話IDを指定しても開かない）
  def selected_conversation(conversations)
    return conversations.first if params[:conversation_id].blank?

    conversations.find { |entry| entry.id == params[:conversation_id].to_i } ||
      current_user.ai_conversations.find_by(id: params[:conversation_id]) ||
      conversations.first
  end

  # 自分の会話に付いた提案だけ実行・却下できる
  def own_proposal
    AiOperationProposal
      .joins(ai_message: :ai_conversation)
      .where(ai_conversations: { user_id: current_user.id })
      .find(params[:id])
  end




  def redirect_back_to_conversation(proposal, notice: nil, alert: nil)
    conversation_id = proposal.ai_message.ai_conversation_id
    redirect_to ai_assistant_path(conversation_id: conversation_id),
                notice: notice, alert: alert
  end
end
