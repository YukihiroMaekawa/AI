# frozen_string_literal: true

# 顧客ポイントの手動増減（顧客詳細画面から）。
# 手動調整は注文に紐付かないため order_number を任意にし、
# 調整理由（reason）を台帳に残せるようにする。
class AddManualAdjustmentToPointTransactions < ActiveRecord::Migration[8.1]
  def change
    add_column :point_transactions, :reason, :string
    change_column_null :point_transactions, :order_number, true
  end
end
