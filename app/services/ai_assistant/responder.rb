# frozen_string_literal: true

# AIアシスタント照会チャットの応答生成。会話履歴を Gemini へ渡し、
# function calling でツール（AiAssistant::Tools）を呼ばせて、最終回答の
# 本文・使ったツール名・グラフ/表の添付・操作提案を返す。
# 操作は提案までで実行はしない（実行はユーザーの確認後）。保存は呼び出し側。
class AiAssistant::Responder
  # 履歴として渡す直近の発言数（長くなりすぎないよう上限を設ける）
  HISTORY_LIMIT = 20
  # ツール呼び出しの往復上限（無限ループ防止）
  MAX_TOOL_ROUNDS = 5

  SYSTEM_INSTRUCTION = <<~TEXT
    あなたは倉庫管理システムの照会アシスタントです。
    在庫・注文・入庫予定・発注などの質問には、必ず用意されたツールで
    実データを確認してから日本語で答えてください。推測で数字を答えないでください。
    使い方（手順）の質問には、必ず manual_search ツールでマニュアルを確認してから
    答えてください。マニュアルに無い手順を推測で答えないでください。
    引当・引当取消・箱割り・箱割り取消を頼まれたら propose_operation ツールで
    提案してください。提案はまだ実行されていません。ユーザーが画面で承認すると
    実行されることを必ず伝えてください。削除・出庫・注文キャンセルは提案できない
    ので、できないことと該当する画面の名前を案内してください。
    回答は簡潔にし、件数や数量などの根拠となる数字を含めてください。
  TEXT

  # user の画面権限で使えるツールだけを Gemini へ渡し、実行する
  def initialize(user:, client: AiAssistant::GeminiClient.new, tools: AiAssistant::Tools)
    @user = user
    @client = client
    @tools = tools
  end

  # 会話の最新質問（履歴の最後の user 発言）に対する回答を生成する。
  # 戻り値は { body:, tool_names:, attachments:, proposals: }。
  # 失敗時は AiAssistant::GeminiClient::Error を上げる。
  def call(conversation)
    contents = build_contents(conversation)
    tool_names = []
    @attachments = { "charts" => [], "tables" => [] }
    @proposals = []

    MAX_TOOL_ROUNDS.times do
      content = request_content(contents)
      parts = content&.dig("parts") || []
      function_calls = parts.filter_map { |part| part["functionCall"] }
      return answer_from(parts, tool_names) if function_calls.empty?

      # モデルの発言（functionCall と thoughtSignature 等）はそのまま戻す
      contents << content
      contents << tool_response_content(function_calls, tool_names)
    end

    raise AiAssistant::GeminiClient::Error.new(:too_many_tool_calls,
                                  "照会が複雑すぎて回答できませんでした。質問を分けて再度お試しください")
  end

  private

  # Gemini へ1往復し、応答候補の content を返す
  def request_content(contents)
    response = @client.generate_content(
      contents: contents,
      system_instruction: SYSTEM_INSTRUCTION,
      tools: @tools.definitions(@user)
    )
    response.dig("candidates", 0, "content")
  end

  # ツール呼び出しが無い応答から最終回答を組み立てる
  def answer_from(parts, tool_names)
    body = parts.filter_map { |part| part["text"] }.join("\n").strip
    if body.empty?
      raise AiAssistant::GeminiClient::Error.new(:empty_response,
                                    "Gemini から回答が返りませんでした。質問を変えて再度お試しください")
    end

    { body: body, tool_names: tool_names.uniq,
      attachments: @attachments, proposals: @proposals }
  end

  # ツールを実行し、結果を Gemini へ戻すための発言を組み立てる
  def tool_response_content(function_calls, tool_names)
    {
      role: "user",
      parts: function_calls.map do |call|
        tool_names << call["name"]
        result = @tools.execute(call["name"], call["args"], user: @user)
        collect_attachments(result)
        {
          functionResponse: {
            name: call["name"],
            response: result
          }
        }
      end
    }
  end

  # ツール結果のグラフ・表・操作提案を回答の添付として拾う
  def collect_attachments(result)
    return unless result.is_a?(Hash)

    chart = result[:chart] || result["chart"]
    table = result[:table] || result["table"]
    proposal = result[:proposal] || result["proposal"]
    @attachments["charts"] << chart if chart
    @attachments["tables"] << table if table
    @proposals << proposal if proposal
  end

  def build_contents(conversation)
    conversation.ai_messages.last(HISTORY_LIMIT).map do |message|
      {
        role: message.user? ? "user" : "model",
        parts: [ { text: message.body } ]
      }
    end
  end
end
