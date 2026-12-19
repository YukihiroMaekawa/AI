# frozen_string_literal: true

class AddDriverDeliveryDetails < ActiveRecord::Migration[8.1]
  def change
    add_column :orders, :delivery_time_slot, :string
    add_column :orders, :recipient_latitude, :decimal, precision: 10, scale: 7
    add_column :orders, :recipient_longitude, :decimal, precision: 10, scale: 7
    add_column :shipment_boxes, :delivered_at, :datetime
  end
end
