# frozen_string_literal: true

# 入庫確定時に明細ごとに入力する賞味期限を、棚・入庫日時と同じ場所に記録する
class AddExpiryDateToInboundScheduleLines < ActiveRecord::Migration[8.1]
  def change
    add_column :inbound_schedule_lines, :expiry_date, :date
  end
end
