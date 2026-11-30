# frozen_string_literal: true

class CreateWebhookDeliveries < ActiveRecord::Migration[8.1]
  def change
    create_table :webhook_deliveries do |t|
      t.references :webhook, null: false, foreign_key: true
      t.string :event, null: false
      # 送信する JSON ボディ全体（{ event, occurred_at, data }）
      t.jsonb :payload, null: false, default: {}
      # 履歴表示用の対象ラベル（例: 注文 ORD-2026-001）
      t.string :subject_label
      t.string :status, null: false, default: "pending"
      t.integer :attempts_count, null: false, default: 0
      t.integer :last_response_code
      t.text :last_error
      t.datetime :last_attempted_at
      t.datetime :delivered_at

      t.timestamps
    end

    add_index :webhook_deliveries, :status
    add_index :webhook_deliveries, :created_at
  end
end
