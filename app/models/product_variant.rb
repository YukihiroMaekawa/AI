# frozen_string_literal: true

# 商品特性（監査は商品側の記録に含めるため個別には記録しない）（販売用商品CD・販売金額・SKU・色・サイズ）。
# 色×サイズごとに1行が本来の姿で、在庫・注文の単位である商品（Product）に
# ぶら下がる。代表特性は商品保存時に自動で用意され、SKU は商品コード、
# 販売金額は商品価格と同期する（注文単価の写し元は従来どおり商品価格）。
class ProductVariant < ApplicationRecord
  belongs_to :product
  has_one :product_registry, dependent: :destroy, inverse_of: :product_variant, autosave: false, validate: false

  validates :sales_code, presence: true, uniqueness: true
  validates :sku, presence: true, uniqueness: true
  validates :price, numericality: { only_integer: true, greater_than_or_equal_to: 0 },
            allow_nil: true

  scope :ordered, -> { order(:id) }
end
