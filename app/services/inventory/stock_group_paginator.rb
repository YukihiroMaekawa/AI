# frozen_string_literal: true

# 在庫一覧の「倉庫×SKU」グループ単位ページング。
# グループがページを跨がないよう、まずグループのキーだけを並び順どおりに
# 数えてページ分だけ切り出し、そのページ分の在庫を再取得してグループ化する。
# SKU単位の集計（ProductVariantStock）もここでマージする。
#
# groups の各要素は表示用ハッシュで、stocks だけは Stock レコードの配列
# （シリアライズは呼び出し側の責務）。
class Inventory::StockGroupPaginator
  GROUPS_PER_PAGE = 20

  def initialize(scope, page:, per_page: GROUPS_PER_PAGE)
    @scope = scope
    @page = [ page.to_i, 1 ].max
    @per_page = per_page
  end

  def groups
    @groups ||= build_groups
  end

  def pagination
    { page: @page, total_pages: total_pages, total_count: total_count }
  end

  def total_count
    @total_count ||= grouped_keys.count.size
  end

  def total_pages
    [ (total_count / @per_page.to_f).ceil, 1 ].max
  end

  private

  # 倉庫 > SKU の2階層でグループ化する（在庫管理の上位キーは倉庫）
  def grouped_keys
    @scope.reorder(Arel.sql("MIN(warehouses.code)"), Arel.sql("MIN(product_variants.sku)"))
          .group("locations.warehouse_id", "stocks.product_variant_id")
  end

  def page_keys
    @page_keys ||= grouped_keys.limit(@per_page).offset((@page - 1) * @per_page)
                               .pluck("locations.warehouse_id", "stocks.product_variant_id")
  end

  def build_groups
    stocks = @scope.where(product_variant_id: page_keys.map(&:last),
                          locations: { warehouse_id: page_keys.map(&:first) }).to_a
    stocks_by_group = stocks.group_by { |stock| [ stock.warehouse.id, stock.product_variant_id ] }
    summaries = ProductVariantStock.where(product_variant_id: stocks.map(&:product_variant_id).uniq)
                  .index_by { |ps| [ ps.product_variant_id, ps.warehouse_id ] }

    page_keys.filter_map do |(warehouse_id, product_variant_id)|
      build_group(stocks_by_group[[ warehouse_id, product_variant_id ]], summaries)
    end
  end

  # グループ1件分の表示用ハッシュ。在庫が再取得できなかったグループは nil（filter_map で落ちる）
  def build_group(stocks, summaries)
    return if stocks.nil?

    warehouse = stocks.first.warehouse
    variant = stocks.first.product_variant
    summary = summaries[[ variant.id, warehouse.id ]]
    {
      warehouse: { id: warehouse.id, code: warehouse.code, name: warehouse.name },
      product_variant: {
        id: variant.id, sku: variant.sku, sales_code: variant.sales_code,
        product_code: variant.product_code, product_name: variant.product_name,
        color: variant.color, size: variant.size, label: variant.sku_label
      },
      total_quantity: summary&.quantity || 0,
      total_allocated: summary&.allocated_quantity || 0,
      total_available: summary&.available_quantity || 0,
      stocks: stocks
    }
  end
end
