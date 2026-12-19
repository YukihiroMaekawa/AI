# frozen_string_literal: true

class CreateAiAgentRequests < ActiveRecord::Migration[8.1]
  def change
    create_table :ai_agent_requests do |t|
      t.string :action_type, null: false
      t.string :source_type, null: false
      t.bigint :source_id, null: false
      t.date :detected_on, null: false
      t.string :title, null: false
      t.text :body, null: false
      t.jsonb :payload, null: false, default: {}
      t.jsonb :result_payload, null: false, default: {}
      t.string :status, null: false, default: "pending"
      t.string :decision_reason
      t.datetime :decided_at
      t.datetime :executed_at
      t.string :result_message
      t.references :decided_by, foreign_key: { to_table: :users }

      t.timestamps
    end

    add_index :ai_agent_requests,
              %i[action_type source_type source_id detected_on],
              unique: true, name: "index_ai_agent_requests_on_source_and_detection"
    add_index :ai_agent_requests, %i[status created_at]
    add_check_constraint :ai_agent_requests,
                         "action_type IN ('purchase_order_draft', 'delivery_notice_draft', " \
                         "'inquiry_reply_draft')",
                         name: "ai_agent_requests_action_type_check"
    add_check_constraint :ai_agent_requests,
                         "(action_type = 'purchase_order_draft' AND source_type = 'ProductVariant') OR " \
                         "(action_type = 'delivery_notice_draft' AND source_type = 'Order') OR " \
                         "(action_type = 'inquiry_reply_draft' AND source_type = 'Inquiry')",
                         name: "ai_agent_requests_source_matches_action_check"
    add_check_constraint :ai_agent_requests,
                         "status IN ('pending', 'approved', 'rejected', 'executed', 'failed')",
                         name: "ai_agent_requests_status_check"
  end
end
