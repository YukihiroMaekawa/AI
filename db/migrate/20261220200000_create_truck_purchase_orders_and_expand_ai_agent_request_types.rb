# frozen_string_literal: true

class CreateTruckPurchaseOrdersAndExpandAiAgentRequestTypes < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :ai_agent_requests, name: "ai_agent_requests_action_type_check"
    remove_check_constraint :ai_agent_requests, name: "ai_agent_requests_source_matches_action_check"
    add_check_constraint :ai_agent_requests,
                         "action_type IN ('purchase_order_draft', 'delivery_notice_draft', " \
                         "'inquiry_reply_draft', 'truck_purchase_order')",
                         name: "ai_agent_requests_action_type_check"
    add_check_constraint :ai_agent_requests,
                         "(action_type = 'purchase_order_draft' AND source_type = 'ProductVariant') OR " \
                         "(action_type = 'delivery_notice_draft' AND source_type = 'Order') OR " \
                         "(action_type = 'inquiry_reply_draft' AND source_type = 'Inquiry') OR " \
                         "(action_type = 'truck_purchase_order' AND source_type = 'Warehouse')",
                         name: "ai_agent_requests_source_matches_action_check"

    create_table :truck_purchase_orders do |t|
      t.references :ai_agent_request, null: false, foreign_key: true, index: { unique: true }
      t.references :warehouse, null: false, foreign_key: { on_delete: :restrict }
      t.string :vehicle_type, null: false
      t.integer :quantity, null: false
      t.date :desired_delivery_on, null: false
      t.text :reason, null: false
      t.string :status, null: false, default: "ordered"
      t.datetime :registered_at

      t.timestamps
    end
    add_check_constraint :truck_purchase_orders, "quantity > 0",
                         name: "truck_purchase_orders_quantity_positive"
    add_check_constraint :truck_purchase_orders, "status IN ('ordered', 'registered')",
                         name: "truck_purchase_orders_status_valid"
  end

  def down
    drop_table :truck_purchase_orders
    remove_check_constraint :ai_agent_requests, name: "ai_agent_requests_action_type_check"
    remove_check_constraint :ai_agent_requests, name: "ai_agent_requests_source_matches_action_check"
    add_check_constraint :ai_agent_requests,
                         "action_type IN ('purchase_order_draft', 'delivery_notice_draft', " \
                         "'inquiry_reply_draft')",
                         name: "ai_agent_requests_action_type_check"
    add_check_constraint :ai_agent_requests,
                         "(action_type = 'purchase_order_draft' AND source_type = 'ProductVariant') OR " \
                         "(action_type = 'delivery_notice_draft' AND source_type = 'Order') OR " \
                         "(action_type = 'inquiry_reply_draft' AND source_type = 'Inquiry')",
                         name: "ai_agent_requests_source_matches_action_check"
  end
end
