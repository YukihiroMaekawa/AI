# frozen_string_literal: true

# ポイント負債・利用状況レポート画面。現在の未使用残高と期限別残高、
# 指定期間の台帳増減、顧客ランク分布を表示する。
# 集計と条件の正規化は Reports::PointReport が担い、画面は表示に徹する。
class PointReportsController < ApplicationController
  def index
    report = build_report
    # 増減行だけページングする（合計・期限別・ランク分布とCSV出力は全件のまま）
    page_rows, pagination = paginate_array(report.movement_rows)
    render inertia: "point_reports/index", props: {
      from: report.from.iso8601,
      to: report.to.iso8601,
      granularity: report.granularity,
      granularity_options: Reports::PointReport.granularity_options,
      summary: serialize_summary(report.summary),
      movement_rows: page_rows.map { |row| serialize_movement(row) },
      pagination: pagination,
      movement_total: serialize_movement(report.movement_total),
      expiry_rows: report.expiry_rows.map { |row| serialize_expiry(row) },
      rank_rows: report.rank_rows.map { |row| serialize_rank(row) }
    }
  end

  def export
    report = build_report
    send_data Reports::PointCsvExporter.new(report).call,
              filename: "points_#{report.from.strftime('%Y%m%d')}_#{report.to.strftime('%Y%m%d')}.csv",
              type: "text/csv"
  end

  private

  def build_report
    Reports::PointReport.new(from: params[:from], to: params[:to],
                             granularity: params[:granularity])
  end

  def serialize_summary(summary)
    {
      liability_points: summary.liability_points,
      customers_with_balance: summary.customers_with_balance,
      total_customers: summary.total_customers,
      lot_remaining_points: summary.lot_remaining_points,
      discrepancy_points: summary.discrepancy_points,
      expiring_soon_points: summary.expiring_soon_points,
      expiring_soon_days: PointLot::EXPIRING_SOON_DAYS,
      overdue_points: summary.overdue_points,
      has_discrepancy: summary.has_discrepancy,
      revocation_debt_points: summary.revocation_debt_points
    }
  end

  def serialize_movement(row)
    {
      key: row.key,
      label: row.label,
      earned_points: row.earned_points,
      redeemed_points: row.redeemed_points,
      refunded_points: row.refunded_points,
      expired_points: row.expired_points,
      revoked_points: row.revoked_points,
      revocation_restored_points: row.revocation_restored_points,
      manual_increase_points: row.manual_increase_points,
      manual_decrease_points: row.manual_decrease_points,
      manual_net_points: row.manual_net_points,
      net_change_points: row.net_change_points,
      expiry_rate_percent: row.expiry_rate_percent
    }
  end

  def serialize_expiry(row)
    {
      key: row.key,
      label: row.label,
      points: row.points,
      customer_count: row.customer_count,
      lot_count: row.lot_count,
      share_percent: row.share_percent
    }
  end

  def serialize_rank(row)
    {
      rank: row.rank,
      label: row.label,
      point_rate_percent: row.point_rate_percent,
      min_cumulative_amount: row.min_cumulative_amount,
      customer_count: row.customer_count,
      customer_share_percent: row.customer_share_percent,
      point_balance: row.point_balance,
      share_percent: row.share_percent
    }
  end
end
