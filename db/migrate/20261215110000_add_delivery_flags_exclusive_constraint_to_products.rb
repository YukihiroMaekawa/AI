# frozen_string_literal: true

# メール便とクール便の同時ONを禁止する。両方付くと箱割りの配送種別
# 判定でメール便が優先され、クール便の要件が黙って消えてしまうため。
# 既存の両方ONの商品は、要件であるクール便を残してメール便を外す。
class AddDeliveryFlagsExclusiveConstraintToProducts < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      UPDATE products SET mail_delivery = FALSE
      WHERE mail_delivery AND cool_delivery
    SQL
    add_check_constraint :products, "NOT (mail_delivery AND cool_delivery)",
                         name: "products_delivery_flags_exclusive"
  end

  def down
    remove_check_constraint :products, name: "products_delivery_flags_exclusive"
  end
end
