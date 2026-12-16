# frozen_string_literal: true

# 在庫日数レポート。SKUごとに全倉庫合計で、
# 在庫日数 = 引当可能数 ÷ 1日あたり出荷量 を出す。
#
# - 引当可能数は Stock#allocatable_quantity の定義どおり
#   （在庫数 − 引当済み数 − 期限切れ数、ロットごとに0で丸める）
# - 出荷実績は出庫日時（ShipmentBox#shipped_at）が期間内の箱明細
#   （ShipmentBoxItem）の数量を、引当元の在庫のSKUで集計する
# - 返品登録のある箱の分は出荷実績から差し引く（返品は需要ではないため。
#   返品登録日ではなく、期間内に出庫された箱が返品されたかどうかで見る）
# - 期間内の純出荷量が0のSKUは「実績なし」で在庫日数は算出不可
#
# 警告区分（7日未満／30日未満）もここで判定し、画面は色付けだけを行う。
class Reports::StockDaysReport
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

  # 警告区分のバッジ色（画面は受け取った色を表示するだけ）
  WARNING_COLORS = {
    "critical" => "red",
    "warning" => "orange",
    "normal" => "teal",
    "no_history" => "gray"
  }.freeze

  Row = Struct.new(
    :product_variant, :total_quantity, :allocatable_quantity,
    :shipped_quantity, :returned_quantity, :net_shipped_quantity,
    :daily_shipment_quantity, :stock_days, :warning_level,
    keyword_init: true
  ) do
    def warning_label
      WARNING_LABELS[warning_level]
    end

    def warning_color
      WARNING_COLORS[warning_level]
    end

    # 出荷実績があるか（1日あたり出荷量を表示するかはサーバーが決める）
    def has_history?
      warning_level != "no_history"
    end
  end

  attr_reader :period_days

  # 画面・CSVの入口で使う期間の正規化（選択肢以外は既定の30日）
  def self.normalize_period_days(value)
    days = value.to_i
    PERIOD_DAYS_OPTIONS.include?(days) ? days : DEFAULT_PERIOD_DAYS
  end

  # shipment_totals_source は出荷実績の集計源（既定は Reports::NetShipmentTotals）。
  # テストではスタブして、在庫日数・警告区分の整形だけを検証できる。
  def initialize(period_days: DEFAULT_PERIOD_DAYS, now: Time.current,
                 shipment_totals_source: Reports::NetShipmentTotals)
    @period_days = self.class.normalize_period_days(period_days)
    @now = now
    @shipment_totals_source = shipment_totals_source
  end

  # 在庫日数の少ない順（欠品が近い順）。実績なしは最後尾、同順位はSKU順
  def rows
    stock_totals = build_stock_totals
    shipment_totals = build_shipment_totals
    ProductVariant.includes(:product).ordered_by_sku.map do |variant|
      build_row(variant, stock_totals[variant.id], shipment_totals[variant.id])
    end.sort_by { |row| [ row.stock_days.nil? ? 1 : 0, row.stock_days || 0, row.product_variant.sku ] }
  end

  private

  def build_row(variant, stock_total, shipment_total)
    total_quantity, allocatable_quantity = stock_total || [ 0, 0 ]
    shipped_quantity, returned_quantity = shipment_total || [ 0, 0 ]
    net_shipped_quantity = shipped_quantity - returned_quantity
    daily = net_shipped_quantity.positive? ? net_shipped_quantity.fdiv(period_days) : 0.0
    stock_days = daily.positive? ? allocatable_quantity / daily : nil

    Row.new(
      product_variant: variant,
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

  # SKUごとの [総在庫, 引当可能数]（全倉庫合計）。
  # 引当可能数の定義は Stock.allocatable_totals_by_product_variant が正
  def build_stock_totals
    allocatable_totals = Stock.allocatable_totals_by_product_variant
    Stock.group(:product_variant_id).sum(:quantity).to_h do |product_variant_id, total|
      [ product_variant_id, [ total, allocatable_totals[product_variant_id] ] ]
    end
  end

  # SKUごとの [期間内出荷量, うち返品分]。定義は Reports::NetShipmentTotals が正
  def build_shipment_totals
    @shipment_totals_source.by_product_variant(period_days: period_days, now: @now)
  end
end
