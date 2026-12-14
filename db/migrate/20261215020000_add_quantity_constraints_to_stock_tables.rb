# 在庫・明細の数量系カラムにDB制約を入れる。
# モデル検証と同じ条件をDBでも担保し、検証を迂回する更新
# （update_column や直接SQL）でも負数・NULLが入らないようにする。
# ポイント・クーポン・売上には既にCHECK制約があるが、在庫系には無かった。
class AddQuantityConstraintsToStockTables < ActiveRecord::Migration[8.1]
  # 0以上（在庫数・引当済み数など、0があり得るもの）
  NON_NEGATIVE = {
    stocks: %i[quantity allocated_quantity expired_quantity],
    product_stocks: %i[quantity allocated_quantity],
    products: %i[low_stock_threshold price],
    order_lines: %i[unit_price coupon_discount_value],
    purchase_order_lines: %i[unit_price],
    sales_records: %i[unit_price]
  }.freeze

  # 1以上（明細数量など、0や負があり得ないもの）
  POSITIVE = {
    allocations: %i[quantity],
    inbound_schedule_lines: %i[quantity],
    order_lines: %i[quantity],
    purchase_order_lines: %i[quantity],
    shipment_box_items: %i[quantity],
    stock_disposals: %i[quantity],
    locations: %i[priority],
    products: %i[weight_grams],
    shipment_boxes: %i[sequence]
  }.freeze

  # モデルで presence 必須なのに NULL 許容だったカラム
  NOT_NULL_COLUMNS = {
    allocations: %i[quantity],
    shipment_box_items: %i[quantity],
    stocks: %i[quantity],
    products: %i[weight_grams]
  }.freeze

  def up
    backfill_nulls
    NOT_NULL_COLUMNS.each do |table, columns|
      columns.each { |column| change_column_null table, column, false }
    end
    NON_NEGATIVE.each do |table, columns|
      columns.each do |column|
        add_check_constraint table, "#{column} >= 0",
                             name: "#{table}_#{column}_non_negative"
      end
    end
    POSITIVE.each do |table, columns|
      columns.each do |column|
        add_check_constraint table, "#{column} > 0",
                             name: "#{table}_#{column}_positive"
      end
    end
    # 容積率は箱容量（100）まで。未設定（NULL）は許容する
    add_check_constraint :products, "volume_rate BETWEEN 1 AND 100",
                         name: "products_volume_rate_range"
    # 税率は TaxCalculator::RATES（8 / 10）。注文明細は価格未設定時 NULL 許容
    add_check_constraint :products, "tax_rate IN (8, 10)",
                         name: "products_tax_rate_valid"
    add_check_constraint :order_lines, "tax_rate IN (8, 10)",
                         name: "order_lines_tax_rate_valid"
    add_check_constraint :purchase_order_lines, "tax_rate IN (8, 10)",
                         name: "purchase_order_lines_tax_rate_valid"
    add_check_constraint :sales_records, "tax_rate IN (8, 10)",
                         name: "sales_records_tax_rate_valid"
  end

  def down
    remove_check_constraint :sales_records, name: "sales_records_tax_rate_valid"
    remove_check_constraint :purchase_order_lines, name: "purchase_order_lines_tax_rate_valid"
    remove_check_constraint :order_lines, name: "order_lines_tax_rate_valid"
    remove_check_constraint :products, name: "products_tax_rate_valid"
    remove_check_constraint :products, name: "products_volume_rate_range"
    POSITIVE.each do |table, columns|
      columns.each do |column|
        remove_check_constraint table, name: "#{table}_#{column}_positive"
      end
    end
    NON_NEGATIVE.each do |table, columns|
      columns.each do |column|
        remove_check_constraint table, name: "#{table}_#{column}_non_negative"
      end
    end
    NOT_NULL_COLUMNS.each do |table, columns|
      columns.each { |column| change_column_null table, column, true }
    end
  end

  private

  # NOT NULL化の前に、既存のNULL行を埋める。
  # 在庫数は0、重量は最小の1、数量不明の明細行は残せないため削除する。
  def backfill_nulls
    execute "UPDATE stocks SET quantity = 0 WHERE quantity IS NULL"
    execute "UPDATE products SET weight_grams = 1 WHERE weight_grams IS NULL"
    execute "DELETE FROM shipment_box_items WHERE quantity IS NULL"
    execute "DELETE FROM allocations WHERE quantity IS NULL"
  end
end
