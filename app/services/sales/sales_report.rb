# frozen_string_literal: true

# 売上集計。計上済み売上データ（SalesRecord）を期間で絞り、
# 期間別（日別／月別）・販売用商品CD別・顧客別に集計する。
# 返品のマイナス計上を含む純額が正で、売上・返品の内訳（税込）も併せて出す。
# 集計と期間・軸の正規化はここが担い、画面は表示に徹する。
class Sales::SalesReport
  GROUPINGS = {
    "period" => "期間別",
    "product" => "販売用商品CD別",
    "customer" => "顧客別"
  }.freeze
  DEFAULT_GROUPING = "period"

  GRANULARITIES = {
    "day" => "日別",
    "month" => "月別"
  }.freeze
  DEFAULT_GRANULARITY = "day"

  # 集計行。label は区分の表示名、sub_label は補助表示（販売用商品CD・顧客コード）
  Row = Struct.new(
    :key, :label, :sub_label, :quantity,
    :sale_amount_including_tax, :return_amount_including_tax,
    :amount_excluding_tax, :tax_amount, :amount_including_tax,
    keyword_init: true
  )

  attr_reader :from, :to, :group_by, :granularity

  def initialize(from: nil, to: nil, group_by: nil, granularity: nil, today: Time.zone.today)
    @from = parse_date(from) || today.beginning_of_month
    @to = parse_date(to) || today
    # 逆転した期間は入れ替えて受け付ける（画面の入力ミスで空表示にしない）
    @from, @to = @to, @from if @from > @to
    @group_by = GROUPINGS.key?(group_by) ? group_by : DEFAULT_GROUPING
    @granularity = GRANULARITIES.key?(granularity) ? granularity : DEFAULT_GRANULARITY
  end

  def self.grouping_options
    GROUPINGS.map { |value, label| { value: value, label: label } }
  end

  def self.granularity_options
    GRANULARITIES.map { |value, label| { value: value, label: label } }
  end

  # 集計軸ごとの行。期間別は時系列順、販売用商品CD別・顧客別は税込純額の大きい順
  def rows
    case group_by
    when "product" then product_rows
    when "customer" then customer_rows
    else period_rows
    end
  end

  # 期間全体の合計（集計軸によらない）
  def total
    build_row(key: "total", label: "合計", sub_label: nil,
              sums: aggregate(scope).take)
  end

  # 価格未設定のため売上に計上されていない明細の件数（出荷完了した注文分）。
  # 売上日を持たないため期間では絞らず、全期間の注意表示として出す
  def unpriced_line_count
    OrderLine.joins(:order)
             .where(orders: { status: Customers::CustomerRank::PURCHASED_STATUSES })
             .where(unit_price: nil)
             .count
  end

  private

  def scope
    SalesRecord.in_period(from, to)
  end

  # 集計の共通部分。売上・返品の内訳は kind で振り分けて合計する
  def aggregate(relation)
    relation.select(
      "SUM(quantity) AS quantity",
      "SUM(CASE WHEN kind = 'sale' THEN amount_including_tax ELSE 0 END) " \
        "AS sale_amount_including_tax",
      "SUM(CASE WHEN kind = 'return' THEN amount_including_tax ELSE 0 END) " \
        "AS return_amount_including_tax",
      "SUM(amount_excluding_tax) AS amount_excluding_tax",
      "SUM(tax_amount) AS tax_amount",
      "SUM(amount_including_tax) AS amount_including_tax"
    )
  end

  def period_rows
    if granularity == "month"
      relation = aggregate(scope)
                 .select("DATE_TRUNC('month', sale_date)::date AS period_start")
                 .group("period_start").order("period_start")
      relation.map do |record|
        month = record.period_start
        build_row(key: month.strftime("%Y-%m"), label: month.strftime("%Y年%-m月"),
                  sub_label: nil, sums: record)
      end
    else
      relation = aggregate(scope).select(:sale_date).group(:sale_date).order(:sale_date)
      relation.map do |record|
        build_row(key: record.sale_date.iso8601,
                  label: record.sale_date.strftime("%Y/%m/%d"),
                  sub_label: nil, sums: record)
      end
    end
  end

  # 販売用商品CD別はスナップショットで集計する。
  # 商品マスターの改名・削除後も計上時点の区分で集計できるようにするため
  def product_rows
    relation = aggregate(scope)
               .select(:sales_code, :product_name, :color, :size)
               .group(:sales_code, :product_name, :color, :size)
               .order(Arel.sql("SUM(amount_including_tax) DESC, sales_code"))
    relation.map do |record|
      label = [ record.product_name, record.color, record.size ].compact_blank.join(" ")
      build_row(key: record.sales_code, label: label,
                sub_label: record.sales_code, sums: record)
    end
  end

  def customer_rows
    relation = aggregate(scope.joins(:customer))
               .select("customers.code AS customer_code, customers.name AS customer_name")
               .group("customers.code, customers.name")
               .order(Arel.sql("SUM(sales_records.amount_including_tax) DESC, customers.code"))
    relation.map do |record|
      build_row(key: record.customer_code, label: record.customer_name,
                sub_label: record.customer_code, sums: record)
    end
  end

  # 集計結果を Row に整える。該当なしの合計は SUM が全て nil になるため
  # to_i で0に寄せる（集計クエリは該当なしでも1行返す）
  def build_row(key:, label:, sub_label:, sums:)
    Row.new(
      key: key, label: label, sub_label: sub_label,
      quantity: sums.quantity.to_i,
      sale_amount_including_tax: sums.sale_amount_including_tax.to_i,
      return_amount_including_tax: sums.return_amount_including_tax.to_i,
      amount_excluding_tax: sums.amount_excluding_tax.to_i,
      tax_amount: sums.tax_amount.to_i,
      amount_including_tax: sums.amount_including_tax.to_i
    )
  end

  def parse_date(value)
    return nil if value.blank?

    Date.parse(value.to_s)
  rescue Date::Error
    nil
  end
end
