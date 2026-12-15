# frozen_string_literal: true

# 未出荷の注文で使用ポイントを変更できるようにするため、ポイント台帳の
# 「注文×種別」一意制約を付与（earned）だけに絞る。変更の差分は
# 利用（redeemed）／返還（refunded）の台帳行として都度残すため、
# 同じ注文に同じ種別の行が複数存在し得る。付与の二重防止は
# 従来どおりこの一意制約と points_earned_at で担保する。
class AllowMultiplePointRedemptionsPerOrder < ActiveRecord::Migration[8.1]
  def up
    remove_index :point_transactions, name: "index_point_transactions_on_order_id_and_kind"
    add_index :point_transactions, %i[order_id kind],
              name: "index_point_transactions_on_order_id_and_kind"
    add_index :point_transactions, %i[order_id kind], unique: true,
              where: "order_id IS NOT NULL AND kind = 'earned'",
              name: "index_point_transactions_on_order_id_earned_unique"
  end

  def down
    remove_index :point_transactions, name: "index_point_transactions_on_order_id_earned_unique"
    remove_index :point_transactions, name: "index_point_transactions_on_order_id_and_kind"
    # 付与取消（ポイント改善2）で一意制約は付与・利用・返還に絞られている
    add_index :point_transactions, %i[order_id kind], unique: true,
              where: "order_id IS NOT NULL AND kind IN ('earned', 'redeemed', 'refunded')",
              name: "index_point_transactions_on_order_id_and_kind"
  end
end
