# frozen_string_literal: true

# 返品時の付与取消で残高が不足した分の未回収ポイントを顧客に持たせる。
# 残高はマイナスにせず、未回収分は将来の付与・返還・手動追加から相殺する
# （Customers::CustomerPoints::ReconcileReturnRevocation 参照）。
# あわせて、ポイント台帳の一意制約を付与・利用・返還（注文に1回だけ）だけに
# 絞る。付与取消・その復元は返品箱ごとに複数行残るため。
class AddPointRevocationDebtToCustomers < ActiveRecord::Migration[8.1]
  def change
    add_column :customers, :point_revocation_debt, :integer, default: 0, null: false
    add_check_constraint :customers, "point_revocation_debt >= 0",
                         name: "customers_point_revocation_debt_non_negative"

    remove_index :point_transactions, name: "index_point_transactions_on_order_id_and_kind"
    add_index :point_transactions, [ :order_id, :kind ],
              unique: true,
              where: "order_id IS NOT NULL AND kind IN ('earned', 'redeemed', 'refunded')",
              name: "index_point_transactions_on_order_id_and_kind"
  end
end
