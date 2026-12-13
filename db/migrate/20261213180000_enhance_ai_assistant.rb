# frozen_string_literal: true

# AIアシスタント強化: 回答へのグラフ・表の添付と、確認待ちの操作提案。
class EnhanceAiAssistant < ActiveRecord::Migration[8.1]
  def change
    add_column :ai_messages, :attachments, :jsonb, default: {}, null: false

    create_table :ai_operation_proposals do |t|
      t.references :ai_message, null: false, foreign_key: true
      t.string :kind, null: false
      t.string :order_number, null: false
      t.string :warehouse_code
      t.string :summary, null: false
      t.string :status, null: false, default: "pending"
      t.string :result_message
      t.datetime :executed_at

      t.timestamps
    end
    add_index :ai_operation_proposals, :status
  end
end
