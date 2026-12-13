# frozen_string_literal: true

# 商品マスターに販売価格（税抜）と消費税率を持たせ、注文明細には
# 注文時点の単価・税率をスナップショットする列を追加する。
# 既存商品の価格は未設定（nil）のままにし、既存注文明細の単価も
# 未設定のままにする（金額は「未設定」として表示する）。
class AddPriceToProductsAndOrderLines < ActiveRecord::Migration[8.1]
  def change
    add_column :products, :price, :integer
    add_column :products, :tax_rate, :integer, null: false, default: 10
    add_column :order_lines, :unit_price, :integer
    add_column :order_lines, :tax_rate, :integer
  end
end
