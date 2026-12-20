# frozen_string_literal: true

# 引当一覧表示用: 複数注文分の「引当可能数の合計」と「充足可否」を、在庫を
# まとめて読み込んで計算する（Orders::OrderAllocator の plans のような按分内訳は作らない）。
# 販売用商品CDごとの合計は plans と同じルール（在庫ごとに引当可能数を丸めて合計）で
# 出すため、表示結果は plans を注文ごとに実行した場合と一致する。
# 引当の実行・取消は Orders::OrderAllocator の責務で、こちらは読み取り専用。
class Orders::AllocationAvailability
  # 戻り値: { order_id => { total_available:, sufficient: } }
  def self.summaries(orders, warehouse:)
    lines_by_order = orders.to_h do |order|
      [ order.id, order.inventory_managed_lines ]
    end
    product_variant_ids = lines_by_order.values.flat_map { |lines| lines.map(&:product_variant_id) }.uniq
    totals = available_totals(product_variant_ids, warehouse)
    lines_by_order.transform_values do |lines|
      {
        total_available: lines.sum { |line| totals[line.product_variant_id] },
        sufficient: lines.all? { |line| totals[line.product_variant_id] >= line.quantity }
      }
    end
  end

  # 販売用商品CDごとの「引当可能数の合計」。対象SKUの在庫を1クエリで読み込む。
  def self.available_totals(product_variant_ids, warehouse)
    return Hash.new(0) if warehouse.nil? || product_variant_ids.empty?

    stocks = Stock.in_warehouse(warehouse.id).where(product_variant_id: product_variant_ids)
    stocks.each_with_object(Hash.new(0)) do |stock, totals|
      totals[stock.product_variant_id] += stock.allocatable_quantity
    end
  end
  private_class_method :available_totals
end
