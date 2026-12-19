# frozen_string_literal: true

# 商品戸籍（SKU単位）に定期配送可否を追加する。
# 定期発送マスターは後で考えるため、ここでは可否の記録だけを持つ。
# 既存SKUは定期配送不可（false）から始める。
class AddSubscriptionDeliveryToProductRegistries < ActiveRecord::Migration[8.1]
  def change
    add_column :product_registries, :subscription_delivery, :boolean,
               default: false, null: false
  end
end
