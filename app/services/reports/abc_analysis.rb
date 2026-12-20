# frozen_string_literal: true

# ABC分析。期間内の純出荷量（返品差引後、在庫日数レポートと同じ基準。
# 定義は Reports::NetShipmentTotals）が多いSKUから並べ、累計構成比で
# A（上位70%まで）／B（90%まで）／C（残り）に分類する。
#
# 分類の境界: そのSKUを加える前の累計構成比が70%未満ならA、
# 90%未満ならB。つまり累計がちょうど70%に達したSKUはAで、
# 次のSKUからBになる（境界をまたぐSKUは上のクラスに入る）。
# 純出荷量0のSKUはCで「実績なし」。
#
# 棚配置の移動提案: ロケーションの優先順位（小さいほど出荷口に近い）を
# 倉庫内の中央値と比較する。
# - AのSKUが中央値より遠い（優先順位が大きい）ロケーションに保管されて
#   いる場合は「出荷口に近いロケーションへの移動を検討」
# - CのSKUが中央値より近いロケーションに保管されている場合は
#   「出荷口から遠いロケーションへの移動を検討」
# - 中央値ちょうど、BのSKU、在庫なしは提案なし。優先順位が全件同値の
#   倉庫では中央値と等しくなるため提案は出ない（未設定の倉庫を
#   勝手に提案対象にしない）。移動先の空き容量は見ない。
#
# 分類・提案の判定はここで行い、画面は表示に徹する。
class Reports::AbcAnalysis
  PERIOD_DAYS_OPTIONS = [ 30, 90, 180 ].freeze
  DEFAULT_PERIOD_DAYS = 90
  A_LIMIT_PERCENT = 70
  B_LIMIT_PERCENT = 90

  SUGGESTION_LABELS = {
    "near" => "出荷口に近いロケーションへの移動を検討",
    "far" => "出荷口から遠いロケーションへの移動を検討"
  }.freeze

  Storage = Struct.new(
    :warehouse_code, :warehouse_name, :location_code, :location_name,
    :location_priority, :shelf_code, :quantity,
    keyword_init: true
  ) do
    def label
      "#{warehouse_code} / #{location_code} #{location_name}" \
        "（優先順位#{location_priority}）/ 棚#{shelf_code}: #{quantity}個"
    end
  end

  Row = Struct.new(
    :product_variant, :shipped_quantity, :returned_quantity, :net_shipped_quantity,
    :share_percent, :cumulative_percent, :classification, :no_history,
    :storages, :suggestion,
    keyword_init: true
  ) do
    def suggestion_label
      SUGGESTION_LABELS[suggestion]
    end
  end

  attr_reader :period_days

  # 画面・CSVの入口で使う期間の正規化（選択肢以外は既定の90日）
  def self.normalize_period_days(value)
    days = value.to_i
    PERIOD_DAYS_OPTIONS.include?(days) ? days : DEFAULT_PERIOD_DAYS
  end

  # shipment_totals_source は出荷実績の集計源（既定は Reports::NetShipmentTotals）。
  # テストではスタブして、分類・構成比の整形だけを検証できる。
  def initialize(period_days: DEFAULT_PERIOD_DAYS, now: Time.current,
                 shipment_totals_source: Reports::NetShipmentTotals)
    @period_days = self.class.normalize_period_days(period_days)
    @now = now
    @shipment_totals_source = shipment_totals_source
  end

  # 純出荷量の多い順（同順位はSKU順）。全SKUを対象にする
  def rows
    shipment_totals = @shipment_totals_source.by_product_variant(period_days: period_days, now: @now)
    storages_by_variant = build_storages
    medians = priority_medians_by_warehouse
    entries = sorted_entries(shipment_totals)
    total_net = entries.sum { |_variant, _shipped, _returned, net| net }

    cumulative = 0
    entries.map do |variant, shipped, returned, net|
      classification = classify(net, cumulative, total_net)
      cumulative += net
      build_row(variant, shipped, returned, net,
                classification: classification, cumulative: cumulative,
                total_net: total_net,
                storages: storages_by_variant[variant.id] || [],
                medians: medians)
    end
  end

  private

  # SKUごとの出荷実績を純出荷量の多い順に並べた
  # [product_variant, shipped, returned, net] の一覧
  def sorted_entries(shipment_totals)
    ProductVariant.inventory_managed.includes(:product).ordered_by_sku.map do |variant|
      shipped, returned = shipment_totals[variant.id] || [ 0, 0 ]
      [ variant, shipped, returned, shipped - returned ]
    end.sort_by { |variant, _shipped, _returned, net| [ -net, variant.sku ] }
  end

  def build_row(variant, shipped, returned, net,
                classification:, cumulative:, total_net:, storages:, medians:)
    Row.new(
      product_variant: variant,
      shipped_quantity: shipped,
      returned_quantity: returned,
      net_shipped_quantity: net,
      share_percent: percent(net, total_net),
      cumulative_percent: total_net.positive? ? percent(cumulative, total_net) : nil,
      classification: classification,
      no_history: net <= 0,
      storages: storages,
      suggestion: suggestion_for(classification, storages, medians)
    )
  end

  def classify(net, cumulative_before, total_net)
    return "C" if net <= 0 || total_net <= 0
    return "A" if cumulative_before * 100 < total_net * A_LIMIT_PERCENT
    return "B" if cumulative_before * 100 < total_net * B_LIMIT_PERCENT

    "C"
  end

  def percent(part, total)
    total.positive? ? (part * 100.0 / total).round(1) : 0.0
  end

  def suggestion_for(classification, storages, medians)
    case classification
    when "A"
      "near" if storages.any? { |s| s.location_priority > medians[s.warehouse_code] }
    when "C"
      "far" if storages.any? { |s| s.location_priority < medians[s.warehouse_code] }
    end
  end

  # SKUごとの保管場所（在庫数>0の棚単位、ロットは合算）。
  # 倉庫コード → 優先順位 → ロケーションコード → 棚コード順
  def build_storages
    by_variant = Hash.new { |hash, key| hash[key] = [] }
    # 在庫ロットを全件読み込まず、SKU×棚の合算をSQLで集計して
    # 表示に必要な列だけを受け取る
    storage_rows.each do |row|
      by_variant[row.product_variant_id] << Storage.new(
        warehouse_code: row.warehouse_code,
        warehouse_name: row.warehouse_name,
        location_code: row.location_code,
        location_name: row.location_name,
        location_priority: row.location_priority,
        shelf_code: row.shelf_code,
        quantity: row.total_quantity
      )
    end
    by_variant.each_value do |list|
      list.sort_by! { |s| [ s.warehouse_code, s.location_priority, s.location_code, s.shelf_code ] }
    end
    by_variant
  end

  def storage_rows
    Stock.where("stocks.quantity > 0")
         .joins(shelf: { location: :warehouse })
         .group("stocks.product_variant_id", "stocks.shelf_id", "warehouses.code",
                "warehouses.name", "locations.code", "locations.name",
                "locations.priority", "shelves.code")
         .select(
           "stocks.product_variant_id AS product_variant_id",
           "warehouses.code AS warehouse_code",
           "warehouses.name AS warehouse_name",
           "locations.code AS location_code",
           "locations.name AS location_name",
           "locations.priority AS location_priority",
           "shelves.code AS shelf_code",
           "SUM(stocks.quantity) AS total_quantity"
         )
  end

  # 倉庫コードごとのロケーション優先順位の中央値
  def priority_medians_by_warehouse
    Location.joins(:warehouse).pluck("warehouses.code", "locations.priority")
            .group_by(&:first)
            .transform_values do |code_and_priorities|
              priorities = code_and_priorities.map(&:last).sort
              middle = priorities.size / 2
              if priorities.size.odd?
                priorities[middle].to_f
              else
                (priorities[middle - 1] + priorities[middle]) / 2.0
              end
            end
  end
end
