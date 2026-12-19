# frozen_string_literal: true

class AddNextAttemptAtToWebhookDeliveries < ActiveRecord::Migration[8.1]
  def up
    add_column :webhook_deliveries, :next_attempt_at, :datetime, if_not_exists: true
    execute <<~SQL
      UPDATE webhook_deliveries
      SET next_attempt_at = CURRENT_TIMESTAMP
      WHERE status = 'pending' AND next_attempt_at IS NULL
    SQL
    add_index :webhook_deliveries, [ :status, :next_attempt_at ], if_not_exists: true
  end

  def down
    remove_index :webhook_deliveries, [ :status, :next_attempt_at ], if_exists: true
    remove_column :webhook_deliveries, :next_attempt_at, if_exists: true
  end
end
