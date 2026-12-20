# frozen_string_literal: true

# 需要予測の発注対象を仕入先ごとにまとめる。
class PurchaseOrders::DemandForecastSuggestions
  Group = Struct.new(:supplier, :rows, keyword_init: true)
  Result = Struct.new(:period_days, :groups, :no_history_rows, :no_supplier_rows, keyword_init: true)

  def self.call(period_days:)
    report = Reports::DemandForecast.new(period_days: period_days)
    rows = report.rows
    supplier_ids = ProductRegistry.where(product_variant_id: rows.map { |row| row.product_variant.id })
                                 .pluck(:product_variant_id, :default_supplier_id).to_h
    eligible_rows = rows.select { |row| row.shortage && row.order_quantity.positive? }
    suppliers = Supplier.where(id: supplier_ids.values.compact).order(:code).index_by(&:id)
    groups = suppliers.filter_map do |id, supplier|
      supplier_rows = eligible_rows.select do |row|
        supplier_ids[row.product_variant.id] == id
      end
      Group.new(supplier: supplier, rows: supplier_rows) if supplier_rows.any?
    end

    Result.new(
      period_days: report.period_days,
      groups: groups,
      no_history_rows: rows.reject(&:has_history?),
      no_supplier_rows: eligible_rows.select { |row| supplier_ids[row.product_variant.id].nil? }
    )
  end
end
