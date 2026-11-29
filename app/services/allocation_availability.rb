# frozen_string_literal: true

# 引当一覧表示用: 複数注文分の「引当可能数の合計」と「充足可否」を、在庫を
# まとめて読み込んで計算する（OrderAllocator の plans のような按分内訳は作らない）。
# 商品ごとの合計は plans と同じルール（在庫ごとに引当可能数を丸めて合計）で
# 出すため、表示結果は plans を注文ごとに実行した場合と一致する。
# 引当の実行・取消は OrderAllocator の責務で、こちらは読み取り専用。
class AllocationAvailability
  # 戻り値: { order_id => { total_available:, sufficient: } }
  def self.summaries(orders, warehouse:)
    lines_by_order = orders.to_h { |order| [ order.id, order.order_lines ] }
    product_ids = lines_by_order.values.flat_map { |lines| lines.map(&:product_id) }.uniq
    totals = available_totals(product_ids, warehouse)
    lines_by_order.transform_values do |lines|
      {
        total_available: lines.sum { |line| totals[line.product_id] },
        sufficient: lines.all? { |line| totals[line.product_id] >= line.quantity }
      }
    end
  end

  # 商品ごとの「引当可能数の合計」。対象商品の在庫を1クエリで読み込む。
  def self.available_totals(product_ids, warehouse)
    return Hash.new(0) if warehouse.nil? || product_ids.empty?

    stocks = Stock.joins(shelf: :location)
                  .where(product_id: product_ids, locations: { warehouse_id: warehouse.id })
    stocks.each_with_object(Hash.new(0)) do |stock, totals|
      totals[stock.product_id] += stock.allocatable_quantity
    end
  end
  private_class_method :available_totals
end
