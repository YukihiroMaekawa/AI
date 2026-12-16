# frozen_string_literal: true

# ABC分析画面の表示用ハッシュ組み立て。分類・移動提案の判定は
# Reports::AbcAnalysis が担い、ここは行と保管場所の整形だけを行う。
class AbcAnalysisSerializer
  def self.row(row)
    {
      sku: row.product_variant.sku,
      product_name: row.product_variant.product_name,
      color: row.product_variant.color,
      size: row.product_variant.size,
      shipped_quantity: row.shipped_quantity,
      returned_quantity: row.returned_quantity,
      net_shipped_quantity: row.net_shipped_quantity,
      share_percent: row.share_percent,
      cumulative_percent: row.cumulative_percent,
      classification: row.classification,
      no_history: row.no_history,
      storages: row.storages.map { |storage| storage_row(storage) },
      suggestion: row.suggestion,
      suggestion_label: row.suggestion_label
    }
  end

  def self.storage_row(storage)
    {
      warehouse_code: storage.warehouse_code,
      warehouse_name: storage.warehouse_name,
      location_code: storage.location_code,
      location_name: storage.location_name,
      location_priority: storage.location_priority,
      shelf_code: storage.shelf_code,
      quantity: storage.quantity,
      label: storage.label
    }
  end
end
