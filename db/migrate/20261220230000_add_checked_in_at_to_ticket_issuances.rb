# frozen_string_literal: true

class AddCheckedInAtToTicketIssuances < ActiveRecord::Migration[8.1]
  def change
    add_column :ticket_issuances, :checked_in_at, :datetime
  end
end
