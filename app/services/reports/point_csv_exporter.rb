# frozen_string_literal: true

# ポイント負債・利用状況レポートのCSVエクスポート。
# 画面と同じ集計を section 列で区切って1ファイルに出す:
# summary（現在の負債）/ movement（期間中の増減）/
# expiry（期限月別残高）/ rank（ランク分布）。
# 集計条件（期間・粒度）も各行に含め、後から見ても条件が分かるようにする。
class Reports::PointCsvExporter < BaseCsvExporter
  HEADERS = %w[
    period_from period_to granularity section key label
    customer_count lot_count point_balance
    earned_points redeemed_points refunded_points expired_points
    revoked_points revocation_restored_points
    manual_increase_points manual_decrease_points manual_net_points
    net_change_points expiry_rate_percent share_percent
  ].freeze

  def initialize(report)
    super(entries(report))
    @report = report
  end

  private

  def entries(report)
    summary_entries(report.summary) +
      report.movement_rows.map { |row| movement_entry(row) } +
      [ movement_entry(report.movement_total) ] +
      report.expiry_rows.map { |row| expiry_entry(row) } +
      report.rank_rows.map { |row| rank_entry(row) }
  end

  def summary_entries(summary)
    [
      {
        section: "summary", key: "liability", label: "未使用残高合計",
        customer_count: summary.customers_with_balance,
        point_balance: summary.liability_points
      },
      {
        section: "summary", key: "revocation_debt", label: "付与取消の未回収分",
        point_balance: summary.revocation_debt_points
      }
    ]
  end

  def movement_entry(row)
    {
      section: "movement", key: row.key, label: row.label,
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

  def expiry_entry(row)
    {
      section: "expiry", key: row.key, label: row.label,
      customer_count: row.customer_count, lot_count: row.lot_count,
      point_balance: row.points, share_percent: row.share_percent
    }
  end

  def rank_entry(row)
    {
      section: "rank", key: row.rank, label: row.label,
      customer_count: row.customer_count, point_balance: row.point_balance,
      share_percent: row.share_percent
    }
  end

  def rows_for(entry)
    [ [
      @report.from.iso8601, @report.to.iso8601, @report.granularity,
      entry[:section], entry[:key], entry[:label],
      entry[:customer_count], entry[:lot_count], entry[:point_balance],
      entry[:earned_points], entry[:redeemed_points], entry[:refunded_points],
      entry[:expired_points], entry[:revoked_points],
      entry[:revocation_restored_points], entry[:manual_increase_points],
      entry[:manual_decrease_points], entry[:manual_net_points],
      entry[:net_change_points], entry[:expiry_rate_percent],
      entry[:share_percent]
    ] ]
  end
end
