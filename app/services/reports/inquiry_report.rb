# frozen_string_literal: true

# 問い合わせ分析。指定期間に受け付けた問い合わせについて、
# 分類別の件数と推移、対応時間（受付から完了まで）、注文との関係、
# やり取りの発言数を集計する。未対応の滞留だけは期間によらない
# 現在時点の状態として出す（古い未対応を期間で隠さないため）。
# 集計と期間・粒度の正規化はここが担い、画面は表示に徹する。
class Reports::InquiryReport
  GRANULARITIES = {
    "day" => "日別",
    "month" => "月別"
  }.freeze
  DEFAULT_GRANULARITY = "day"

  # 発言数の分布区分（上限なしの最後の区分は max が nil）
  MESSAGE_BUCKETS = [
    { key: "0", label: "0件", max: 0 },
    { key: "1", label: "1件", max: 1 },
    { key: "2", label: "2件", max: 2 },
    { key: "3", label: "3件", max: 3 },
    { key: "4", label: "4件", max: 4 },
    { key: "5_plus", label: "5件以上", max: nil }
  ].freeze

  # 未対応の滞留日数区分（上限なしの最後の区分は max_days が nil）
  STALE_BUCKETS = [
    { key: "0_1", label: "1日以内", max_days: 1 },
    { key: "2_3", label: "2〜3日", max_days: 3 },
    { key: "4_7", label: "4〜7日", max_days: 7 },
    { key: "8_14", label: "8〜14日", max_days: 14 },
    { key: "15_30", label: "15〜30日", max_days: 30 },
    { key: "31_plus", label: "31日以上", max_days: nil }
  ].freeze

  OLDEST_LIMIT = 20
  STALE_ALERT_DAYS = 7

  Summary = Struct.new(
    :total_count, :unhandled_count, :in_progress_count, :completed_count,
    :completion_rate_percent, :average_response_hours, :median_response_hours,
    :max_response_hours, :average_message_count, :order_linked_count,
    :order_linked_rate_percent, :distinct_order_count, :orders_in_period_count,
    :orders_with_inquiry_rate_percent, :current_unhandled_count,
    :stale_over_alert_count, :stale_alert_days, :average_unhandled_age_days,
    :oldest_unhandled_age_days,
    keyword_init: true
  )

  CategoryRow = Struct.new(
    :key, :label, :count, :share_percent, :completed_count,
    :completion_rate_percent, :average_response_hours, :median_response_hours,
    :max_response_hours, :average_message_count, :order_linked_count,
    :order_linked_rate_percent,
    keyword_init: true
  )

  TrendRow = Struct.new(:key, :label, :total_count, :category_counts, keyword_init: true)

  BucketRow = Struct.new(:key, :label, :count, :share_percent, keyword_init: true)

  OldestRow = Struct.new(
    :id, :subject, :category_label, :received_on, :age_days, :message_count,
    :order_number,
    keyword_init: true
  )

  attr_reader :from, :to, :granularity, :today, :now

  def initialize(from: nil, to: nil, granularity: nil, today: Time.zone.today,
                 now: Time.current)
    @today = today
    @now = now
    @from = parse_date(from) || today.beginning_of_month
    @to = parse_date(to) || today
    # 逆転した期間は入れ替えて受け付ける（画面の入力ミスで空表示にしない）
    @from, @to = @to, @from if @from > @to
    @granularity = GRANULARITIES.key?(granularity) ? granularity : DEFAULT_GRANULARITY
  end

  def self.granularity_options
    GRANULARITIES.map { |value, label| { value: value, label: label } }
  end

  def summary
    @summary ||= begin
      record = aggregate(period_scope).take
      total = record.total_count.to_i
      completed = record.completed_count.to_i
      linked = record.order_linked_count.to_i
      distinct_orders = record.distinct_order_count.to_i
      orders_in_period = Order.where(created_at: period_range).count
      stale = stale_aggregate
      Summary.new(
        total_count: total,
        unhandled_count: record.unhandled_count.to_i,
        in_progress_count: record.in_progress_count.to_i,
        completed_count: completed,
        completion_rate_percent: percent(completed, total),
        average_response_hours: rounded_hours(record.average_response_hours),
        median_response_hours: rounded_hours(record.median_response_hours),
        max_response_hours: rounded_hours(record.max_response_hours),
        average_message_count: rounded(record.average_message_count),
        order_linked_count: linked,
        order_linked_rate_percent: percent(linked, total),
        distinct_order_count: distinct_orders,
        orders_in_period_count: orders_in_period,
        orders_with_inquiry_rate_percent: percent(distinct_orders, orders_in_period),
        current_unhandled_count: stale[:count],
        stale_over_alert_count: stale[:over_alert_count],
        stale_alert_days: STALE_ALERT_DAYS,
        average_unhandled_age_days: stale[:average_age_days],
        oldest_unhandled_age_days: stale[:oldest_age_days]
      )
    end
  end

  # 分類別の件数・完了率・対応時間・発言数・注文紐付け。
  # 件数0の分類も行として返す
  def category_rows
    @category_rows ||= begin
      records = aggregate(period_scope).select(:category).group(:category)
                                      .index_by(&:category)
      total = summary.total_count
      Inquiry::CATEGORIES.map do |key, label|
        record = records[key]
        count = record&.total_count.to_i
        completed = record&.completed_count.to_i
        linked = record&.order_linked_count.to_i
        CategoryRow.new(
          key: key, label: label, count: count,
          share_percent: percent(count, total),
          completed_count: completed,
          completion_rate_percent: percent(completed, count),
          average_response_hours: rounded_hours(record&.average_response_hours),
          median_response_hours: rounded_hours(record&.median_response_hours),
          max_response_hours: rounded_hours(record&.max_response_hours),
          average_message_count: rounded(record&.average_message_count),
          order_linked_count: linked,
          order_linked_rate_percent: percent(linked, count)
        )
      end
    end
  end

  # 期間内の推移。問い合わせのあった日／月だけを時系列順に返し、
  # 分類別の内訳を category_counts に持つ
  def trend_rows
    @trend_rows ||= begin
      relation = period_scope
                 .select("#{period_expression} AS period_start", :category,
                         "COUNT(*) AS inquiries_count")
                 .group("period_start", :category).order("period_start")
      grouped = relation.group_by(&:period_start)
      grouped.map do |period_start, records|
        counts = Inquiry::CATEGORIES.keys.index_with { 0 }
        records.each { |record| counts[record.category] = record.inquiries_count.to_i }
        TrendRow.new(
          key: period_key(period_start), label: period_label(period_start),
          total_count: counts.values.sum, category_counts: counts
        )
      end
    end
  end

  # やり取りの発言数の分布（期間内に受け付けた問い合わせが対象）
  def message_rows
    @message_rows ||= bucket_rows(MESSAGE_BUCKETS, message_bucket_counts, summary.total_count)
  end

  # 未対応の滞留日数の分布（現在時点。期間では絞らない）
  def stale_rows
    @stale_rows ||= bucket_rows(STALE_BUCKETS, stale_bucket_counts,
                                summary.current_unhandled_count)
  end

  # 滞留の長い未対応（古い順に上限まで）
  def oldest_rows
    @oldest_rows ||= Inquiry.unhandled.includes(:order)
                            .left_joins(:inquiry_messages)
                            .select("inquiries.*", "COUNT(inquiry_messages.id) AS messages_count")
                            .group("inquiries.id")
                            .order(created_at: :asc, id: :asc)
                            .limit(OLDEST_LIMIT)
                            .map do |inquiry|
      OldestRow.new(
        id: inquiry.id, subject: inquiry.subject,
        category_label: inquiry.category_label,
        received_on: inquiry.created_at.in_time_zone.to_date.iso8601,
        age_days: age_days(inquiry.created_at),
        message_count: inquiry.messages_count.to_i,
        order_number: inquiry.order&.order_number
      )
    end
  end

  private

  def period_range
    starts_at = Time.zone.local(from.year, from.month, from.day)
    ends_at = Time.zone.local(to.year, to.month, to.day) + 1.day
    starts_at...ends_at
  end

  def period_scope
    Inquiry.where(created_at: period_range)
  end

  # 問い合わせごとの発言数を引くサブクエリ（発言0件も含めるため LEFT JOIN）
  def with_message_counts(relation)
    counts = InquiryMessage.group(:inquiry_id)
                           .select(:inquiry_id, "COUNT(*) AS messages_count")
    relation.joins(
      "LEFT JOIN (#{counts.to_sql}) message_counts " \
      "ON message_counts.inquiry_id = inquiries.id"
    )
  end

  RESPONSE_HOURS_SQL =
    "(EXTRACT(EPOCH FROM (inquiries.completed_at - inquiries.created_at)) / 3600.0)"

  # 件数・状態別・対応時間・発言数・注文紐付けの集計の共通部分
  def aggregate(relation)
    with_message_counts(relation).select(
      "COUNT(*) AS total_count",
      "SUM(CASE WHEN inquiries.status = 'unhandled' THEN 1 ELSE 0 END) AS unhandled_count",
      "SUM(CASE WHEN inquiries.status = 'in_progress' THEN 1 ELSE 0 END) AS in_progress_count",
      "SUM(CASE WHEN inquiries.status = 'completed' THEN 1 ELSE 0 END) AS completed_count",
      "AVG(#{RESPONSE_HOURS_SQL}) FILTER (WHERE inquiries.completed_at IS NOT NULL) " \
        "AS average_response_hours",
      "percentile_cont(0.5) WITHIN GROUP (ORDER BY #{RESPONSE_HOURS_SQL}) " \
        "FILTER (WHERE inquiries.completed_at IS NOT NULL) AS median_response_hours",
      "MAX(#{RESPONSE_HOURS_SQL}) FILTER (WHERE inquiries.completed_at IS NOT NULL) " \
        "AS max_response_hours",
      "AVG(COALESCE(message_counts.messages_count, 0)) AS average_message_count",
      "SUM(CASE WHEN inquiries.order_id IS NOT NULL THEN 1 ELSE 0 END) AS order_linked_count",
      "COUNT(DISTINCT inquiries.order_id) AS distinct_order_count"
    )
  end

  def message_bucket_counts
    values = with_message_counts(period_scope)
             .pluck(Arel.sql("COALESCE(message_counts.messages_count, 0)"))
    bucket_counts(values, MESSAGE_BUCKETS.map { |bucket| bucket[:max] })
  end

  def stale_bucket_counts
    age_sql = Inquiry.sanitize_sql_array(
      [ "FLOOR(EXTRACT(EPOCH FROM (?::timestamp - inquiries.created_at)) / 86400)", now.utc ]
    )
    bucket_counts(Inquiry.unhandled.pluck(Arel.sql(age_sql)),
                  STALE_BUCKETS.map { |bucket| bucket[:max_days] })
  end

  # 値の区分ごとの件数を、区分インデックス→件数のハッシュで返す
  def bucket_counts(values, maxima)
    counts = Hash.new(0)
    values.each do |value|
      index = maxima.index { |max| max.nil? || value.to_i <= max }
      counts[index] += 1
    end
    counts
  end

  def bucket_rows(buckets, counts, total)
    buckets.each_with_index.map do |bucket, index|
      count = counts.fetch(index, 0)
      BucketRow.new(key: bucket[:key], label: bucket[:label], count: count,
                    share_percent: percent(count, total))
    end
  end

  # 現在の未対応の滞留集計（件数・注意日数超え・平均／最長滞留日数）
  def stale_aggregate
    @stale_aggregate ||= begin
      age_sql = "EXTRACT(EPOCH FROM (?::timestamp - inquiries.created_at)) / 86400.0"
      record = Inquiry.unhandled.select(
        "COUNT(*) AS total_count",
        Inquiry.sanitize_sql_array(
          [ "SUM(CASE WHEN inquiries.created_at < ? THEN 1 ELSE 0 END) AS over_alert_count",
            now - STALE_ALERT_DAYS.days ]
        ),
        Inquiry.sanitize_sql_array([ "AVG(#{age_sql}) AS average_age_days", now.utc ]),
        Inquiry.sanitize_sql_array([ "MAX(#{age_sql}) AS oldest_age_days", now.utc ])
      ).take
      {
        count: record.total_count.to_i,
        over_alert_count: record.over_alert_count.to_i,
        average_age_days: rounded(record.average_age_days),
        oldest_age_days: rounded(record.oldest_age_days)
      }
    end
  end

  def age_days(created_at)
    ((now - created_at) / 1.day).floor
  end

  # 受付日時はUTC保存のため、業務日付（Asia/Tokyo）へ寄せてから区切る
  def period_expression
    local_created_at =
      "(inquiries.created_at AT TIME ZONE 'UTC' " \
      "AT TIME ZONE '#{Time.zone.tzinfo.identifier}')"
    return "#{local_created_at}::date" if granularity == "day"

    "DATE_TRUNC('month', #{local_created_at})::date"
  end

  def period_key(period_start)
    return period_start.strftime("%Y-%m") if granularity == "month"

    period_start.iso8601
  end

  def period_label(period_start)
    return period_start.strftime("%Y年%-m月") if granularity == "month"

    period_start.strftime("%Y/%m/%d")
  end

  # 割合（%）。分母0のときは0%として返す
  def percent(numerator, denominator)
    return 0.0 if denominator.to_i <= 0

    (numerator.to_f * 100 / denominator).round(1)
  end

  def rounded(value)
    return nil if value.nil?

    value.to_f.round(1)
  end

  alias rounded_hours rounded

  def parse_date(value)
    return nil if value.blank?

    Date.parse(value.to_s)
  rescue Date::Error
    nil
  end
end
