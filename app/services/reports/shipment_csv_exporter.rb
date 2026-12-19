# frozen_string_literal: true

# 出荷レポートのCSVエクスポート。画面と同じ集計（日別・配送業者別）を全件出す。
class Reports::ShipmentCsvExporter < BaseCsvExporter
  HEADERS = %w[date carrier carrier_label order_count amount_including_tax].freeze

  def initialize(report)
    super(report.rows)
  end

  private

  def rows_for(row)
    [ [ row.date, row.carrier, row.carrier_label, row.order_count, row.amount_including_tax ] ]
  end
end
