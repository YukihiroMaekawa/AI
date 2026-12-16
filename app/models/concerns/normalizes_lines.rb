# frozen_string_literal: true

# 明細を持つヘッダーモデル（注文・入庫予定）で共用する、画面フォームの
# 明細パラメータの正規化。
# 生の [{ product_variant_id:, quantity: }, ...] について、空行（商品未選択）を
# 除外し、同じ商品は数量を合算して [{ product_variant_id:, quantity: }, ...] を返す。
module NormalizesLines
  extend ActiveSupport::Concern

  class_methods do
    def normalize_lines(raw_lines)
      merged = {}
      raw_lines.each do |line|
        product_variant_id = line[:product_variant_id].to_i
        next if product_variant_id <= 0

        merged[product_variant_id] = (merged[product_variant_id] || 0) + line[:quantity].to_i
      end
      merged.map { |product_variant_id, quantity| { product_variant_id: product_variant_id, quantity: quantity } }
    end
  end
end
