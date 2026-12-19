# frozen_string_literal: true

class AddDispatchClaimedAtToWebhookDeliveries < ActiveRecord::Migration[8.1]
  def change
    add_column :webhook_deliveries, :dispatch_claimed_at, :datetime, if_not_exists: true
  end
end
