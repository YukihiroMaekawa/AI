# frozen_string_literal: true

# 返品理由・商品別の返品件数と税込金額を、返品登録日で集計する。
# 返品金額は SalesRecord に負数で保存されるため、レポートでは正数に直す。
class Reports::ReturnReasonReport
  Summary = Struct.new(:return_count, :amount_including_tax, keyword_init: true)
  ReasonRow = Struct.new(
    :key, :label, :count, :amount_including_tax, :share_percent,
    keyword_init: true
  )
  ProductRow = Struct.new(
    :key, :product_name, :sku, :count, :amount_including_tax,
    keyword_init: true
  )

  attr_reader :from, :to

  def initialize(from: nil, to: nil, today: Time.zone.today)
    @from = parse_date(from) || today.beginning_of_month
    @to = parse_date(to) || today
    @from, @to = @to, @from if @from > @to
  end

  def summary
    @summary ||= Summary.new(
      return_count: return_scope.count,
      amount_including_tax: return_scope.joins(
        "INNER JOIN sales_records ON sales_records.shipment_return_id = shipment_returns.id " \
        "AND sales_records.kind = 'return'"
      )
                                       .sum("(-sales_records.amount_including_tax)").to_i
    )
  end

  # 返品の無い理由も0件で表示し、割合の分母は期間内の返品件数とする
  def reason_rows
    @reason_rows ||= begin
      records = return_scope.joins(:return_reason)
                            .joins("LEFT JOIN sales_records " \
                                   "ON sales_records.shipment_return_id = shipment_returns.id " \
                                   "AND sales_records.kind = 'return'")
                            .select(
                              "shipment_returns.return_reason_id",
                              "COUNT(DISTINCT shipment_returns.id) AS return_count",
                              "COALESCE(SUM(-sales_records.amount_including_tax), 0) " \
                                "AS amount_including_tax"
                            )
                            .group("shipment_returns.return_reason_id")
                            .index_by(&:return_reason_id)

      ReturnReason.ordered.map do |reason|
        record = records[reason.id]
        count = record&.return_count.to_i
        ReasonRow.new(
          key: reason.code, label: reason.name, count: count,
          amount_including_tax: record&.amount_including_tax.to_i,
          share_percent: percent(count, summary.return_count)
        )
      end
    end
  end

  # 商品名・SKUは計上時点のスナップショットを使い、返品に含まれる商品別に集計
  def product_rows
    @product_rows ||= begin
      items = ShipmentBoxItem.joins(:allocation)
                             .select(:shipment_box_id, "allocations.order_line_id")
                             .group(:shipment_box_id, "allocations.order_line_id")
      sku = "COALESCE(sales_records.sku, product_variants.sku)"
      product_name = "COALESCE(sales_records.product_name, products.name)"
      return_scope
        .joins("INNER JOIN (#{items.to_sql}) returned_items " \
               "ON returned_items.shipment_box_id = shipment_returns.shipment_box_id")
        .joins("INNER JOIN order_lines ON order_lines.id = returned_items.order_line_id")
        .joins("INNER JOIN product_variants ON product_variants.id = order_lines.product_variant_id")
        .joins("INNER JOIN products ON products.id = product_variants.product_id")
        .joins("LEFT JOIN sales_records ON sales_records.shipment_return_id = shipment_returns.id " \
               "AND sales_records.order_line_id = order_lines.id " \
               "AND sales_records.kind = 'return'")
        .select(
          "#{sku} AS sku", "#{product_name} AS product_name",
          "COUNT(DISTINCT shipment_returns.id) AS return_count",
          "COALESCE(SUM(-sales_records.amount_including_tax), 0) AS amount_including_tax"
        )
        .group(Arel.sql(sku), Arel.sql(product_name))
        .order(Arel.sql("COALESCE(SUM(-sales_records.amount_including_tax), 0) DESC, sku"))
        .map do |record|
          ProductRow.new(
            key: "#{record.sku}:#{record.product_name}",
            product_name: record.product_name, sku: record.sku,
            count: record.return_count.to_i,
            amount_including_tax: record.amount_including_tax.to_i
          )
        end
    end
  end

  private

  def return_scope
    @return_scope ||= ShipmentReturn.where(created_at: period_range)
  end

  def period_range
    starts_at = Time.zone.local(from.year, from.month, from.day)
    ends_at = Time.zone.local(to.year, to.month, to.day) + 1.day
    starts_at...ends_at
  end

  def percent(numerator, denominator)
    return 0.0 if denominator.to_i <= 0

    (numerator.to_f * 100 / denominator).round(1)
  end

  def parse_date(value)
    return nil if value.blank?

    Date.parse(value.to_s)
  rescue Date::Error
    nil
  end
end
