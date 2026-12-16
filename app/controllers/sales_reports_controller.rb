# frozen_string_literal: true

# 売上管理画面。計上済み売上データを期間別（日別／月別）・販売用商品CD別・顧客別に
# 集計して表示する。集計と条件の正規化は Sales::SalesReport が担い、画面は表示に徹する。
class SalesReportsController < ApplicationController
  def index
    report = build_report
    # 表示だけページングする（合計行とCSV出力は全件のまま）
    page_rows, pagination = paginate_array(report.rows)
    render inertia: "sales_reports/index", props: {
      from: report.from.iso8601,
      to: report.to.iso8601,
      group_by: report.group_by,
      group_label: Sales::SalesReport::GROUPINGS.fetch(report.group_by),
      granularity: report.granularity,
      show_granularity: report.group_by == "period",
      grouping_options: Sales::SalesReport.grouping_options,
      granularity_options: Sales::SalesReport.granularity_options,
      rows: page_rows.map { |row| serialize(row) },
      pagination: pagination,
      total: serialize(report.total),
      unpriced_line_count: report.unpriced_line_count
    }
  end

  def export
    report = build_report
    send_data Sales::SalesCsvExporter.new(report).call,
              filename: "sales_#{report.from.strftime('%Y%m%d')}_#{report.to.strftime('%Y%m%d')}.csv",
              type: "text/csv"
  end

  private

  def build_report
    Sales::SalesReport.new(from: params[:from], to: params[:to],
                    group_by: params[:group_by], granularity: params[:granularity])
  end

  def serialize(row)
    {
      key: row.key,
      label: row.label,
      sub_label: row.sub_label,
      quantity: row.quantity,
      sale_amount_including_tax: row.sale_amount_including_tax,
      return_amount_including_tax: row.return_amount_including_tax,
      amount_excluding_tax: row.amount_excluding_tax,
      tax_amount: row.tax_amount,
      amount_including_tax: row.amount_including_tax
    }
  end
end
