# frozen_string_literal: true

# 出荷レポート。計上済みの売上（出荷完了日＝売上日）を元に、
# 日別・配送業者別の出荷件数（注文数）と金額（税込。返品は含めない）を集計する。
# 配送業者が未指定の注文は既定の配送業者として数える（Order#effective_carrier と同じ）。
# 集計と期間の正規化はここが担い、画面は表示に徹する。
class Reports::ShipmentReport
  Row = Struct.new(:key, :date, :carrier, :carrier_label, :order_count,
                   :amount_including_tax, keyword_init: true)

  attr_reader :from, :to

  def initialize(from: nil, to: nil, today: Time.zone.today)
    @from = parse_date(from) || today.beginning_of_month
    @to = parse_date(to) || today
    # 逆転した期間は入れ替えて受け付ける（画面の入力ミスで空表示にしない）
    @from, @to = @to, @from if @from > @to
  end

  # 日付の昇順、同じ日は配送業者の定義順
  def rows
    @rows ||= grouped_records.map do |record|
      carrier = record.carrier
      Row.new(key: "#{record.sale_date.iso8601}:#{carrier}", date: record.sale_date.iso8601,
              carrier: carrier, carrier_label: Order::CARRIERS.fetch(carrier, carrier),
              order_count: record.order_count.to_i,
              amount_including_tax: record.amount.to_i)
    end.sort_by { |row| [ row.date, carrier_rank(row.carrier) ] }
  end

  # 期間全体の合計。注文は複数日・複数業者に跨らないため行の合計と一致する
  def total
    record = base_scope.select("COUNT(DISTINCT sales_records.order_id) AS order_count",
                               "SUM(sales_records.amount_including_tax) AS amount").take
    Row.new(key: "total", date: nil, carrier: nil, carrier_label: "合計",
            order_count: record.order_count.to_i, amount_including_tax: record.amount.to_i)
  end

  private

  def base_scope
    SalesRecord.sale.in_period(from, to).joins(:order)
  end

  def grouped_records
    carrier_sql = "COALESCE(NULLIF(orders.carrier, ''), '#{Order::DEFAULT_CARRIER}')"
    base_scope
      .select("sales_records.sale_date", "#{carrier_sql} AS carrier",
              "COUNT(DISTINCT sales_records.order_id) AS order_count",
              "SUM(sales_records.amount_including_tax) AS amount")
      .group("sales_records.sale_date", Arel.sql(carrier_sql))
  end

  def carrier_rank(carrier)
    Order::CARRIERS.keys.index(carrier) || Order::CARRIERS.size
  end

  def parse_date(value)
    return nil if value.blank?

    Date.parse(value.to_s)
  rescue Date::Error
    nil
  end
end
