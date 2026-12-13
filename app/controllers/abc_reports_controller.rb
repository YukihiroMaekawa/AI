# frozen_string_literal: true

# ABC分析画面。期間内の純出荷量の累計構成比で商品をA/B/Cに分類し、
# ロケーション優先順位に基づく棚配置の移動提案を表示する。
# 集計期間は30／90／180日から切り替えられる（既定90日）。
# 分類と提案の判定は Reports::AbcAnalysis が担い、画面は表示に徹する。
class AbcReportsController < ApplicationController
  def index
    report = build_report
    render inertia: "abc_reports/index", props: {
      period_days: report.period_days,
      period_options: Reports::AbcAnalysis::PERIOD_DAYS_OPTIONS,
      rows: report.rows.map { |row| serialize(row) }
    }
  end

  def export
    report = build_report
    send_data Reports::AbcCsvExporter.new(report.rows, period_days: report.period_days).call,
              filename: "abc_analysis_#{Time.zone.today.strftime('%Y%m%d')}.csv",
              type: "text/csv"
  end

  private

  def build_report
    Reports::AbcAnalysis.new(period_days: params[:period_days])
  end

  def serialize(row)
    {
      product_code: row.product.code,
      product_name: row.product.name,
      shipped_quantity: row.shipped_quantity,
      returned_quantity: row.returned_quantity,
      net_shipped_quantity: row.net_shipped_quantity,
      share_percent: row.share_percent,
      cumulative_percent: row.cumulative_percent,
      classification: row.classification,
      no_history: row.no_history,
      storages: row.storages.map { |storage| serialize_storage(storage) },
      suggestion: row.suggestion,
      suggestion_label: row.suggestion_label
    }
  end

  def serialize_storage(storage)
    {
      warehouse_code: storage.warehouse_code,
      warehouse_name: storage.warehouse_name,
      location_code: storage.location_code,
      location_name: storage.location_name,
      location_priority: storage.location_priority,
      shelf_code: storage.shelf_code,
      quantity: storage.quantity,
      label: storage.label
    }
  end
end
