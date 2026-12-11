# frozen_string_literal: true

# 在庫日数レポート。商品ごとに全倉庫合計で、
# 在庫日数 = 引当可能数 ÷ 1日あたり出荷量 を出す。
#
# - 引当可能数は Stock#allocatable_quantity の定義どおり
#   （在庫数 − 引当済み数 − 期限切れ数、ロットごとに0で丸める）
# - 出荷実績は出庫日時（ShipmentBox#shipped_at）が期間内の箱明細
#   （ShipmentBoxItem）の数量を、引当元の在庫の商品で集計する
# - 返品登録のある箱の分は出荷実績から差し引く（返品は需要ではないため。
#   返品登録日ではなく、期間内に出庫された箱が返品されたかどうかで見る）
# - 期間内の純出荷量が0の商品は「実績なし」で在庫日数は算出不可
#
# 警告区分（7日未満／30日未満）もここで判定し、画面は色付けだけを行う。
class StockDaysReport
  PERIOD_DAYS_OPTIONS = [ 30, 90, 180 ].freeze
  DEFAULT_PERIOD_DAYS = 30
  CRITICAL_DAYS = 7
  WARNING_DAYS = 30

  WARNING_LABELS = {
    "critical" => "7日未満",
    "warning" => "30日未満",
    "normal" => "30日以上",
    "no_history" => "実績なし"
  }.freeze

  Row = Struct.new(
    :product, :total_quantity, :allocatable_quantity,
    :shipped_quantity, :returned_quantity, :net_shipped_quantity,
    :daily_shipment_quantity, :stock_days, :warning_level,
    keyword_init: true
  ) do
    def warning_label
      WARNING_LABELS[warning_level]
    end
  end

  attr_reader :period_days

  # 画面・CSVの入口で使う期間の正規化（選択肢以外は既定の30日）
  def self.normalize_period_days(value)
    days = value.to_i
    PERIOD_DAYS_OPTIONS.include?(days) ? days : DEFAULT_PERIOD_DAYS
  end

  def initialize(period_days: DEFAULT_PERIOD_DAYS, now: Time.current)
    @period_days = self.class.normalize_period_days(period_days)
    @now = now
  end

  # 在庫日数の少ない順（欠品が近い順）。実績なしは最後尾、同順位は商品コード順
  def rows
    stock_totals = build_stock_totals
    shipment_totals = build_shipment_totals
    Product.order(:code).map do |product|
      build_row(product, stock_totals[product.id], shipment_totals[product.id])
    end.sort_by { |row| [ row.stock_days.nil? ? 1 : 0, row.stock_days || 0, row.product.code ] }
  end

  private

  def build_row(product, stock_total, shipment_total)
    total_quantity, allocatable_quantity = stock_total || [ 0, 0 ]
    shipped_quantity, returned_quantity = shipment_total || [ 0, 0 ]
    net_shipped_quantity = shipped_quantity - returned_quantity
    daily = net_shipped_quantity.positive? ? net_shipped_quantity.fdiv(period_days) : 0.0
    stock_days = daily.positive? ? allocatable_quantity / daily : nil

    Row.new(
      product: product,
      total_quantity: total_quantity,
      allocatable_quantity: allocatable_quantity,
      shipped_quantity: shipped_quantity,
      returned_quantity: returned_quantity,
      net_shipped_quantity: net_shipped_quantity,
      daily_shipment_quantity: daily.round(2),
      stock_days: stock_days&.round(1),
      warning_level: warning_level(stock_days)
    )
  end

  def warning_level(stock_days)
    return "no_history" if stock_days.nil?
    return "critical" if stock_days < CRITICAL_DAYS
    return "warning" if stock_days < WARNING_DAYS

    "normal"
  end

  # 商品ごとの [総在庫, 引当可能数]（全倉庫合計）
  def build_stock_totals
    totals = {}
    Stock.pluck(:product_id, :quantity, :allocated_quantity, :expired_quantity)
         .each do |product_id, quantity, allocated, expired|
      total, allocatable = totals[product_id] || [ 0, 0 ]
      totals[product_id] = [
        total + quantity,
        allocatable + [ quantity - allocated - expired, 0 ].max
      ]
    end
    totals
  end

  # 商品ごとの [期間内出荷量, うち返品分]。
  # 出庫日時が期間内（直近 period_days 日間）の箱明細を対象にする
  def build_shipment_totals
    totals = {}
    shipped_items_in_period.each do |product_id, quantity, returned|
      shipped, returned_quantity = totals[product_id] || [ 0, 0 ]
      totals[product_id] = [
        shipped + quantity,
        returned_quantity + (returned ? quantity : 0)
      ]
    end
    totals
  end

  def shipped_items_in_period
    ShipmentBoxItem
      .joins(shipment_box: [], allocation: :stock)
      .joins("LEFT JOIN shipment_returns " \
             "ON shipment_returns.shipment_box_id = shipment_boxes.id")
      .where(shipment_boxes: { shipped_at: (@now - period_days.days)..@now })
      .pluck("stocks.product_id", :quantity,
             Arel.sql("shipment_returns.id IS NOT NULL"))
  end
end
