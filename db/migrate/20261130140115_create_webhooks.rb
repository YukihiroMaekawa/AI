# frozen_string_literal: true

class CreateWebhooks < ActiveRecord::Migration[8.1]
  def change
    create_table :webhooks do |t|
      t.string :name, null: false
      t.string :url, null: false
      t.string :secret, null: false
      t.boolean :enabled, null: false, default: true
      # 購読するイベント名の配列（WebhookEventCatalog の名前）
      t.jsonb :events, null: false, default: []

      t.timestamps
    end
  end
end
