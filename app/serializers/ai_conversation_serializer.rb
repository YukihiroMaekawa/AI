# frozen_string_literal: true

# AIアシスタントの会話履歴一覧・選択中会話の表示整形。
# コントローラはパラメータ解釈と応答だけに保つ（シリアライザーの線引き）。
class AiConversationSerializer
  def initialize(conversation)
    @conversation = conversation
  end

  def base
    {
      id: @conversation.id,
      title: @conversation.title,
      updated_at: @conversation.updated_at.iso8601
    }
  end
end
