# frozen_string_literal: true

class AddTicketIssuedAtToOrders < ActiveRecord::Migration[8.1]
  def change
    add_column :orders, :ticket_issued_at, :datetime
  end
end
