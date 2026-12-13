# frozen_string_literal: true

# 滞留在庫レポート。商品ごとに全倉庫合計で、最終出荷からの日数が
# しきい値以上の商品を滞留として出す。
#
# - 最終出荷日は出庫日時（ShipmentBox#shipped_at）の最大値。
#   返品登録があっても最終出荷日は変わらない（返品は出荷実績ではない）
# - 出荷実績が一度もない商品は、商品登録日からの日数で判定する
# - 在庫数（総在庫）が0の商品は対象外
# - 現在庫数は在庫日数レポートと同じく総在庫と引当可能数を併記する
#   （引当可能数は Stock#allocatable_quantity の定義どおり）
#
# 滞留の判定と並び順はここで決め、画面は表示だけを行う。
class Reports::StagnantStockReport
  THRESHOLD_DAYS_OPTIONS = [ 30, 60, 90 ].freeze
  DEFAULT_THRESHOLD_DAYS = 30

  Row = Struct.new(
    :product, :total_quantity, :allocatable_quantity,
    :last_shipped_on, :stagnant_days,
    keyword_init: true
  )

  attr_reader :threshold_days

  # 画面・CSVの入口で使うしきい値の正規化（選択肢以外は既定の30日）
  def self.normalize_threshold_days(value)
    days = value.to_i
    THRESHOLD_DAYS_OPTIONS.include?(days) ? days : DEFAULT_THRESHOLD_DAYS
  end

  def initialize(threshold_days: DEFAULT_THRESHOLD_DAYS, today: Date.current)
    @threshold_days = self.class.normalize_threshold_days(threshold_days)
    @today = today
  end

  # 滞留日数の長い順。同順位は商品コード順
  def rows
    stock_totals = build_stock_totals
    last_shipped_dates = build_last_shipped_dates
    # 在庫のある商品だけを、表示と判定に必要な列だけ読む
    stocked_ids = stock_totals.select { |_id, (total, _allocatable)| total.positive? }.keys
    Product.select(:id, :code, :name, :created_at).where(id: stocked_ids)
           .order(:code).filter_map do |product|
      build_row(product, stock_totals[product.id], last_shipped_dates[product.id])
    end.sort_by { |row| [ -row.stagnant_days, row.product.code ] }
  end

  private

  def build_row(product, stock_total, last_shipped_on)
    total_quantity, allocatable_quantity = stock_total

    base_date = last_shipped_on || product.created_at.to_date
    stagnant_days = (@today - base_date).to_i
    return nil if stagnant_days < threshold_days

    Row.new(
      product: product,
      total_quantity: total_quantity,
      allocatable_quantity: allocatable_quantity,
      last_shipped_on: last_shipped_on,
      stagnant_days: stagnant_days
    )
  end

  # 商品ごとの [総在庫, 引当可能数]（全倉庫合計）。
  # 引当可能数の定義は Stock.allocatable_totals_by_product が正
  def build_stock_totals
    allocatable_totals = Stock.allocatable_totals_by_product
    Stock.group(:product_id).sum(:quantity).to_h do |product_id, total|
      [ product_id, [ total, allocatable_totals[product_id] ] ]
    end
  end

  # 商品ごとの最終出荷日（出庫日時の最大値の日付）。
  # 返品登録のある箱も出庫日基準で数える（返品で最終出荷日は変わらない）
  def build_last_shipped_dates
    ShipmentBoxItem
      .joins(shipment_box: [], allocation: :stock)
      .where.not(shipment_boxes: { shipped_at: nil })
      .group("stocks.product_id")
      .maximum("shipment_boxes.shipped_at")
      .transform_values(&:to_date)
  end
end
