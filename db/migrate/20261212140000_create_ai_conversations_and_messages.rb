# frozen_string_literal: true

# AIアシスタント照会チャットの会話履歴。
# 認証がないため利用者区別はせず、全会話を共有する。
class CreateAiConversationsAndMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :ai_conversations do |t|
      t.string :title, null: false

      t.timestamps
    end

    create_table :ai_messages do |t|
      t.references :ai_conversation, null: false, foreign_key: true
      # user（質問）/ assistant（回答）
      t.string :role, null: false
      t.text :body, null: false
      # 回答生成に失敗したときの理由（成功時は nil）
      t.string :error_message
      # 回答時に使った照会ツール名の一覧（表示と監査の補助）
      t.jsonb :tool_names, null: false, default: []

      t.timestamps
    end
  end
end
