# frozen_string_literal: true

# AIアシスタント照会チャットの応答生成。会話履歴を Gemini へ渡し、
# function calling で読み取り専用ツール（AiAssistantTools）を呼ばせて、
# 最終回答の本文と使ったツール名を返す。保存は呼び出し側が行う。
class AiAssistantResponder
  # 履歴として渡す直近の発言数（長くなりすぎないよう上限を設ける）
  HISTORY_LIMIT = 20
  # ツール呼び出しの往復上限（無限ループ防止）
  MAX_TOOL_ROUNDS = 5

  SYSTEM_INSTRUCTION = <<~TEXT
    あなたは倉庫管理システムの照会アシスタントです。
    在庫・注文・入庫予定・発注などの質問には、必ず用意されたツールで
    実データを確認してから日本語で答えてください。推測で数字を答えないでください。
    あなたは読み取り専用で、引当・出庫・登録などの業務操作はできません。
    操作を頼まれたら、できないことと、該当する画面の名前を案内してください。
    回答は簡潔にし、件数や数量などの根拠となる数字を含めてください。
  TEXT

  def initialize(client: GeminiClient.new, tools: AiAssistantTools)
    @client = client
    @tools = tools
  end

  # 会話の最新質問（履歴の最後の user 発言）に対する回答を生成する。
  # 戻り値は { body:, tool_names: }。失敗時は GeminiClient::Error を上げる。
  def respond(conversation)
    contents = build_contents(conversation)
    tool_names = []

    MAX_TOOL_ROUNDS.times do
      response = @client.generate_content(
        contents: contents,
        system_instruction: SYSTEM_INSTRUCTION,
        tools: @tools.definitions
      )
      content = response.dig("candidates", 0, "content")
      parts = content&.dig("parts") || []
      function_calls = parts.filter_map { |part| part["functionCall"] }

      if function_calls.empty?
        body = parts.filter_map { |part| part["text"] }.join("\n").strip
        if body.empty?
          raise GeminiClient::Error.new(:empty_response,
                                        "Gemini から回答が返りませんでした。質問を変えて再度お試しください")
        end

        return { body: body, tool_names: tool_names.uniq }
      end

      # モデルの発言（functionCall と thoughtSignature 等）はそのまま戻す
      contents << content
      contents << {
        role: "user",
        parts: function_calls.map do |call|
          tool_names << call["name"]
          {
            functionResponse: {
              name: call["name"],
              response: @tools.execute(call["name"], call["args"])
            }
          }
        end
      }
    end

    raise GeminiClient::Error.new(:too_many_tool_calls,
                                  "照会が複雑すぎて回答できませんでした。質問を分けて再度お試しください")
  end

  private

  def build_contents(conversation)
    conversation.ai_messages.last(HISTORY_LIMIT).map do |message|
      {
        role: message.user? ? "user" : "model",
        parts: [ { text: message.body } ]
      }
    end
  end
end
