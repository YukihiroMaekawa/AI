# frozen_string_literal: true

class AddArrivalWindowsToOrders < ActiveRecord::Migration[8.1]
  def change
    add_column :orders, :arrival_window_start_at, :datetime
    add_column :orders, :arrival_window_end_at, :datetime
    add_check_constraint :orders,
                         "(arrival_window_start_at IS NULL AND arrival_window_end_at IS NULL) OR " \
                         "(arrival_window_start_at IS NOT NULL AND arrival_window_end_at IS NOT NULL " \
                         "AND arrival_window_start_at < arrival_window_end_at)",
                         name: "orders_arrival_window_valid"
  end
end
