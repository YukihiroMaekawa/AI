# frozen_string_literal: true

# 直近28日間のSKU別売上数量から、選択期間の需要と発注目安を算出する。
# 実績は日別・週別に併せて返し、集計・不足判定・絞り込みはサーバー側で行う。
class Reports::DemandForecast
  HISTORY_DAYS = 28
  PERIOD_OPTIONS = [
    { value: 7, label: "7日" }.freeze,
    { value: 14, label: "14日" }.freeze,
    { value: 30, label: "30日" }.freeze
  ].freeze
  PERIOD_DAYS_OPTIONS = PERIOD_OPTIONS.map { |option| option[:value] }.freeze
  DEFAULT_PERIOD_DAYS = 7
  SHORTAGE_FILTER_LABEL = "不足が見込まれる商品だけ表示"
  EMPTY_MESSAGES = {
    "false" => "商品が登録されていません",
    "true" => "不足が見込まれる商品はありません"
  }.freeze
  SHORTAGE_LABELS = {
    "shortage" => "不足見込み",
    "sufficient" => "充足",
    "no_history" => "実績なし"
  }.freeze
  SHORTAGE_COLORS = {
    "shortage" => "red",
    "sufficient" => "teal",
    "no_history" => "gray"
  }.freeze

  Day = Struct.new(:date, :quantity, keyword_init: true)
  Week = Struct.new(:label, :quantity, keyword_init: true)
  Row = Struct.new(
    :product_variant, :current_stock, :allocatable_stock, :sales_quantity, :daily_average,
    :forecast_demand, :shortage, :status, :order_quantity, :daily_history, :weekly_history,
    keyword_init: true
  ) do
    def has_history?
      sales_quantity.positive?
    end

    def shortage_label
      SHORTAGE_LABELS[status]
    end

    def shortage_color
      SHORTAGE_COLORS[status]
    end
  end

  attr_reader :period_days, :shortage_only, :history_from, :history_to

  def empty_message
    EMPTY_MESSAGES[shortage_only.to_s]
  end

  def self.normalize_period_days(value)
    days = value.to_i
    PERIOD_DAYS_OPTIONS.include?(days) ? days : DEFAULT_PERIOD_DAYS
  end

  def self.normalize_shortage_only(value)
    value == true || %w[1 true on].include?(value.to_s.downcase)
  end

  def initialize(period_days: DEFAULT_PERIOD_DAYS, shortage_only: false, today: Time.zone.today)
    @period_days = self.class.normalize_period_days(period_days)
    @shortage_only = self.class.normalize_shortage_only(shortage_only)
    @history_to = today
    @history_from = today - HISTORY_DAYS + 1
  end

  def rows
    stock_totals = Stock.group(:product_variant_id).sum(:quantity)
    allocatable_totals = Stock.allocatable_totals_by_product_variant
    daily_totals = SalesRecord.where(kind: "sale", sale_date: history_from..history_to)
                              .where.not(product_variant_id: nil)
                              .group(:product_variant_id, :sale_date).sum(:quantity)

    ProductVariant.inventory_managed.includes(:product).ordered_by_sku.filter_map do |variant|
      row = build_row(variant, stock_totals[variant.id].to_i,
                      allocatable_totals[variant.id].to_i, daily_totals)
      next if shortage_only && !row.shortage

      row
    end.sort_by { |row| [ row.shortage ? 0 : 1, row.product_variant.sku ] }
  end

  private

  def build_row(variant, current_stock, allocatable_stock, daily_totals)
    daily_history = HISTORY_DAYS.times.map do |offset|
      date = history_from + offset
      Day.new(date: date, quantity: daily_totals[[ variant.id, date ]].to_i)
    end
    sales_quantity = daily_history.sum(&:quantity)
    forecast = sales_quantity.positive? ? sales_quantity.fdiv(HISTORY_DAYS) * period_days : nil
    shortage = forecast.present? && forecast > allocatable_stock

    Row.new(
      product_variant: variant,
      current_stock: current_stock,
      allocatable_stock: allocatable_stock,
      sales_quantity: sales_quantity,
      daily_average: sales_quantity.positive? ? (sales_quantity.fdiv(HISTORY_DAYS)).round(2) : nil,
      forecast_demand: forecast&.round(2),
      shortage: shortage,
      status: sales_quantity.zero? ? "no_history" : (shortage ? "shortage" : "sufficient"),
      order_quantity: shortage ? [ forecast.ceil - allocatable_stock, 0 ].max : 0,
      daily_history: daily_history,
      weekly_history: weekly_history(daily_history)
    )
  end

  def weekly_history(daily_history)
    daily_history.each_slice(7).map do |days|
      Week.new(
        label: "#{days.first.date.strftime('%-m/%-d')}〜#{days.last.date.strftime('%-m/%-d')}",
        quantity: days.sum(&:quantity)
      )
    end
  end
end
