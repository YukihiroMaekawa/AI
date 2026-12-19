# frozen_string_literal: true

# 返品理由別・商品別の返品集計CSV。
class Reports::ReturnReasonCsvExporter < BaseCsvExporter
  HEADERS = %w[
    period_from period_to section key label sku count amount_including_tax share_percent
  ].freeze

  def initialize(report)
    super(report.reason_rows.map { |row| [ "reason", row ] } +
            report.product_rows.map { |row| [ "product", row ] })
    @report = report
  end

  private

  def rows_for(entry)
    section, row = entry
    label = section == "reason" ? row.label : row.product_name
    [
      [
        @report.from.iso8601, @report.to.iso8601, section, row.key, label,
        section == "product" ? row.sku : nil,
        row.count, row.amount_including_tax,
        section == "reason" ? row.share_percent : nil
      ]
    ]
  end
end
