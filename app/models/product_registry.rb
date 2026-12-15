# frozen_string_literal: true

# 商品戸籍（SKUの属性情報）。危険物・割れ物の取扱属性はここが保存先で、
# 商品（Product）からは hazardous / fragile として委譲で読み書きする。
class ProductRegistry < ApplicationRecord
  belongs_to :product_variant
end
