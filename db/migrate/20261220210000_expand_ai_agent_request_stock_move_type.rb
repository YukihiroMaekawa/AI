# frozen_string_literal: true

class ExpandAiAgentRequestStockMoveType < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :ai_agent_requests, name: "ai_agent_requests_action_type_check"
    remove_check_constraint :ai_agent_requests, name: "ai_agent_requests_source_matches_action_check"
    add_check_constraint :ai_agent_requests,
                         "action_type IN ('purchase_order_draft', 'delivery_notice_draft', " \
                         "'inquiry_reply_draft', 'truck_purchase_order', 'stock_move_application')",
                         name: "ai_agent_requests_action_type_check"
    add_check_constraint :ai_agent_requests,
                         "(action_type = 'purchase_order_draft' AND source_type = 'ProductVariant') OR " \
                         "(action_type = 'delivery_notice_draft' AND source_type = 'Order') OR " \
                         "(action_type = 'inquiry_reply_draft' AND source_type = 'Inquiry') OR " \
                         "(action_type = 'truck_purchase_order' AND source_type = 'Warehouse') OR " \
                         "(action_type = 'stock_move_application' AND source_type = 'Stock')",
                         name: "ai_agent_requests_source_matches_action_check"
  end

  def down
    raise ActiveRecord::IrreversibleMigration,
          "Stock-move requests cannot be represented by the previous check constraints"
  end
end
