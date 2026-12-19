# frozen_string_literal: true

class CreatePointAdjustmentRequests < ActiveRecord::Migration[8.1]
  def change
    create_table :point_adjustment_requests do |t|
      t.references :customer, null: false, foreign_key: true
      t.references :requester, null: false, foreign_key: { to_table: :users }
      t.references :approver, null: false, foreign_key: { to_table: :users }
      t.string :direction, null: false
      t.integer :points, null: false
      t.string :reason
      t.string :status, null: false, default: "pending"
      t.string :decision_reason
      t.datetime :decided_at
      t.timestamps
    end

    add_check_constraint :point_adjustment_requests,
                         "direction IN ('increase', 'decrease')",
                         name: "point_adjustment_requests_direction_check"
    add_check_constraint :point_adjustment_requests, "points > 0",
                         name: "point_adjustment_requests_points_check"
    add_check_constraint :point_adjustment_requests,
                         "status IN ('pending', 'approved', 'rejected')",
                         name: "point_adjustment_requests_status_check"
    add_check_constraint :point_adjustment_requests, "requester_id <> approver_id",
                         name: "point_adjustment_requests_separation_check"
    add_index :point_adjustment_requests, [ :approver_id, :status, :created_at ],
              name: "index_point_adjustment_requests_for_approver"
    add_index :point_adjustment_requests, [ :requester_id, :status, :created_at ],
              name: "index_point_adjustment_requests_for_requester"
  end
end
