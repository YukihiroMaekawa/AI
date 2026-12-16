# frozen_string_literal: true

# 在庫日数（引当可能数 ÷ 1日あたり出荷量）の少ない商品の一覧
class AiAssistant::Tools::StockDaysReport < AiAssistant::Tools::Base
  def self.definition
    {
      name: "stock_days_report",
      description: "在庫日数（引当可能数 ÷ 1日あたり出荷量）の少ない商品の一覧",
      parameters: {
        type: "OBJECT",
        properties: {
          period_days: { type: "INTEGER", description: "集計期間（#{Reports::StockDaysReport::PERIOD_DAYS_OPTIONS.join(' / ')} 日、" \
                         "既定#{Reports::StockDaysReport::DEFAULT_PERIOD_DAYS}日）" }
        }
      }
    }
  end

  # report はテストでスタブ入力（行データ）を渡せるよう注入可能にする
  def initialize(args, report: nil, user: nil)
    super(args, user: user)
    @report = report
  end

  def call
    report = @report || ::Reports::StockDaysReport.new(period_days: args["period_days"])
    {
      period_days: report.period_days,
      rows: report.rows.first(LIMIT).map do |row|
        {
          code: row.product_variant.sku, name: row.product_variant.product_name,
          allocatable_quantity: row.allocatable_quantity,
          stock_days: row.stock_days&.round(1),
          warning_label: row.warning_label
        }
      end
    }
  end
end
