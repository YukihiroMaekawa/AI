# frozen_string_literal: true

class CreateWebhookDeliveryAttempts < ActiveRecord::Migration[8.1]
  def change
    create_table :webhook_delivery_attempts do |t|
      t.references :webhook_delivery, null: false, foreign_key: true
      t.integer :attempt_number, null: false
      t.integer :response_code
      t.text :error_message
      t.boolean :succeeded, null: false, default: false

      t.timestamps
    end

    add_index :webhook_delivery_attempts, %i[webhook_delivery_id attempt_number],
              unique: true, name: "index_webhook_attempts_on_delivery_and_number"
  end
end
