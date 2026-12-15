# frozen_string_literal: true

# ポイント負債・利用状況レポート。
# 現在の未使用残高（将来の割引原資）と期限別残高、指定期間の台帳増減、
# 現在の顧客ランク分布を集計する。集計と期間・粒度の正規化はここが担い、
# 画面は表示に徹する。
#
# 失効率は「期間中の失効 ÷ 期間中の増加（付与＋返還＋手動追加＋付与取消の復元）」とする。
# 増加が無い期間は分母が定まらないため nil（画面では「—」）にする。
class Reports::PointReport
  GRANULARITIES = {
    "day" => "日別",
    "month" => "月別"
  }.freeze
  DEFAULT_GRANULARITY = "day"

  Summary = Struct.new(
    :liability_points, :customers_with_balance, :total_customers,
    :lot_remaining_points, :discrepancy_points, :expiring_soon_points,
    :overdue_points, :has_discrepancy, :revocation_debt_points,
    keyword_init: true
  )

  MovementRow = Struct.new(
    :key, :label, :earned_points, :redeemed_points, :refunded_points,
    :expired_points, :revoked_points, :revocation_restored_points,
    :manual_increase_points, :manual_decrease_points,
    :manual_net_points, :net_change_points, :expiry_rate_percent,
    keyword_init: true
  )

  ExpiryRow = Struct.new(
    :key, :label, :points, :customer_count, :lot_count, :share_percent,
    keyword_init: true
  )

  RankRow = Struct.new(
    :rank, :label, :point_rate_percent, :min_cumulative_amount,
    :customer_count, :customer_share_percent, :point_balance, :share_percent,
    keyword_init: true
  )

  attr_reader :from, :to, :granularity, :today

  def initialize(from: nil, to: nil, granularity: nil, today: Time.zone.today)
    @today = today
    @from = parse_date(from) || today.beginning_of_month
    @to = parse_date(to) || today
    # 逆転した期間は入れ替えて受け付ける（画面の入力ミスで空表示にしない）
    @from, @to = @to, @from if @from > @to
    @granularity = GRANULARITIES.key?(granularity) ? granularity : DEFAULT_GRANULARITY
  end

  def self.granularity_options
    GRANULARITIES.map { |value, label| { value: value, label: label } }
  end

  # 現在時点のポイント負債。残高合計とロット残り合計は一致するのが正で、
  # ずれがあれば画面で注意表示できるよう差分も返す
  def summary
    @summary ||= begin
      liability = Customer.sum(:point_balance)
      lot_remaining = PointLot.available.sum(:remaining_points)
      discrepancy = liability - lot_remaining
      Summary.new(
        liability_points: liability,
        customers_with_balance: Customer.where("point_balance > 0").count,
        total_customers: Customer.count,
        lot_remaining_points: lot_remaining,
        discrepancy_points: discrepancy,
        expiring_soon_points: PointLot.expiring_soon(today).sum(:remaining_points),
        overdue_points: PointLot.overdue(today).sum(:remaining_points),
        has_discrepancy: discrepancy != 0,
        revocation_debt_points: Customer.sum(:point_revocation_debt)
      )
    end
  end

  # 期間中の台帳増減。日別／月別で、動きのあった期間だけを時系列順に返す
  def movement_rows
    @movement_rows ||= begin
      relation = aggregate(movement_scope)
                 .select("#{period_expression} AS period_start")
                 .group("period_start").order("period_start")
      relation.map { |record| build_movement_row(record.period_start, record) }
    end
  end

  # 期間全体の台帳増減合計（粒度によらない）
  def movement_total
    @movement_total ||= build_movement_row(
      nil, aggregate(movement_scope).take, key: "total", label: "合計"
    )
  end

  # 現在残っているポイントを有効期限の月ごとに集計する。
  # 期限を過ぎて失効待ちのロットも、期限月の行として含める
  def expiry_rows
    @expiry_rows ||= begin
      total = summary.lot_remaining_points
      relation = PointLot.available
                         .select(
                           "DATE_TRUNC('month', expires_on)::date AS expiry_month",
                           "SUM(remaining_points) AS points",
                           "COUNT(DISTINCT customer_id) AS customer_count",
                           "COUNT(*) AS lot_count"
                         )
                         .group("expiry_month").order("expiry_month")
      relation.map do |record|
        month = record.expiry_month
        ExpiryRow.new(
          key: month.strftime("%Y-%m"),
          label: month.strftime("%Y年%-m月"),
          points: record.points.to_i,
          customer_count: record.customer_count.to_i,
          lot_count: record.lot_count.to_i,
          share_percent: percent(record.points.to_i, total)
        )
      end
    end
  end

  # 現在の顧客ランク分布。ランク判定の正は Customers::CustomerRank で、
  # 顧客が0人のランクも行として返す
  def rank_rows
    @rank_rows ||= begin
      customers = Customer.select(:id, :point_balance).to_a
      infos = Customers::CustomerRank.infos_for(customers)
      grouped = customers.group_by { |customer| infos.fetch(customer.id)[:rank] }
      total_customers = customers.size
      total_balance = summary.liability_points

      Customers::CustomerRank::TIERS.map do |tier|
        members = grouped.fetch(tier[:rank], [])
        balance = members.sum(&:point_balance)
        RankRow.new(
          rank: tier[:rank],
          label: "ランク#{tier[:rank]}",
          point_rate_percent: tier[:point_rate_percent],
          min_cumulative_amount: tier[:min_cumulative_amount],
          customer_count: members.size,
          customer_share_percent: percent(members.size, total_customers),
          point_balance: balance,
          share_percent: percent(balance, total_balance)
        )
      end
    end
  end

  private

  def movement_scope
    starts_at = Time.zone.local(from.year, from.month, from.day)
    ends_at = Time.zone.local(to.year, to.month, to.day) + 1.day
    PointTransaction.where(created_at: starts_at...ends_at)
  end

  # 台帳の種別ごとにポイント数を振り分けて合計する
  def aggregate(relation)
    relation.select(
      *PointTransaction::KINDS.keys.map do |kind|
        "SUM(CASE WHEN kind = '#{kind}' THEN points ELSE 0 END) AS #{kind}_points"
      end
    )
  end

  # 台帳日時はUTC保存のため、業務日付（Asia/Tokyo）へ寄せてから区切る
  def period_expression
    local_created_at =
      "(point_transactions.created_at AT TIME ZONE 'UTC' " \
      "AT TIME ZONE '#{Time.zone.tzinfo.identifier}')"
    return "#{local_created_at}::date" if granularity == "day"

    "DATE_TRUNC('month', #{local_created_at})::date"
  end

  def build_movement_row(period_start, sums, key: nil, label: nil)
    earned = sums.earned_points.to_i
    redeemed = sums.redeemed_points.to_i
    refunded = sums.refunded_points.to_i
    expired = sums.expired_points.to_i
    revoked = sums.revoked_points.to_i
    revocation_restored = sums.revocation_restored_points.to_i
    manual_increase = sums.manual_increase_points.to_i
    manual_decrease = sums.manual_decrease_points.to_i
    increases = earned + refunded + manual_increase + revocation_restored

    MovementRow.new(
      key: key || period_key(period_start),
      label: label || period_label(period_start),
      earned_points: earned,
      redeemed_points: redeemed,
      refunded_points: refunded,
      expired_points: expired,
      revoked_points: revoked,
      revocation_restored_points: revocation_restored,
      manual_increase_points: manual_increase,
      manual_decrease_points: manual_decrease,
      manual_net_points: manual_increase - manual_decrease,
      net_change_points: increases - redeemed - expired - revoked - manual_decrease,
      expiry_rate_percent: increases.positive? ? percent(expired, increases) : nil
    )
  end

  def period_key(period_start)
    granularity == "month" ? period_start.strftime("%Y-%m") : period_start.iso8601
  end

  def period_label(period_start)
    if granularity == "month"
      period_start.strftime("%Y年%-m月")
    else
      period_start.strftime("%Y/%m/%d")
    end
  end

  # 割合（%）。分母0のときは0%として返す
  def percent(numerator, denominator)
    return 0.0 if denominator.to_i <= 0

    (numerator.to_f * 100 / denominator).round(2)
  end

  def parse_date(value)
    return nil if value.blank?

    Date.parse(value.to_s)
  rescue Date::Error
    nil
  end
end
