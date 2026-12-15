# frozen_string_literal: true

# 商品マスター画面用の表示整形。梱包種別・取扱いのラベルや
# 1箱あたり個数（容積率からの導出値）はサーバー側の結果を渡す。
# API 用の Api::V1::ProductSerializer（コード形式の契約）とは別に、
# 画面の形として独立させる。
class ProductSerializer
  def initialize(product)
    @product = product
  end

  def base
    {
      id: @product.id,
      code: @product.code,
      name: @product.name,
      category: @product.category,
      weight_grams: @product.weight_grams,
      packing_type: @product.packing_type,
      packing_label: @product.packing_label,
      mail_delivery: @product.mail_delivery,
      cool_delivery: @product.cool_delivery,
      fragile: @product.fragile,
      hazardous: @product.hazardous,
      handling_badges: @product.handling_badges,
      default_supplier_id: @product.default_supplier_id,
      default_supplier_label: @product.default_supplier&.label,
      volume_rate: @product.volume_rate,
      low_stock_threshold: @product.low_stock_threshold,
      price: @product.price,
      tax_rate: @product.tax_rate,
      coupon: @product.coupon,
      units_per_box: @product.units_per_box,
      image_url: @product.image_path,
      product_plan_id: @product.product_plan_id,
      product_plan_label: @product.product_plan&.label,
      sales_code: @product.sales_code,
      sku: @product.default_variant.sku,
      color: @product.color,
      size: @product.size,
      orderable: @product.orderable_on?
    }
  end

  # 編集フォーム用。未設定の任意項目は入力欄の空文字として渡す。
  # 画像は現在の表示用URL（image_url）と、新規アップロード用の空欄を分ける
  def form
    base.merge(volume_rate: @product.volume_rate || "",
               low_stock_threshold: @product.low_stock_threshold || "",
               default_supplier_id: @product.default_supplier_id || "",
               price: @product.price || "",
               product_plan_id: @product.product_plan_id || "",
               image: nil,
               remove_image: false)
  end
end
