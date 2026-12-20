# frozen_string_literal: true

# 商品マスター画面用の表示整形。商品はコード・名称・企画だけを持ち、
# 販売用商品CD・SKU・色・サイズ・販売金額は商品特性、
# カテゴリ・梱包サイズ・容積率・取扱いなどは商品戸籍の値として特性ごとに渡す。
class ProductSerializer
  def initialize(product)
    @product = product
  end

  def self.blank_form
    {
      code: "", name: "", product_plan_id: "",
      venue_id: "",
      product_variants_attributes: [ blank_variant_form ]
    }
  end

  def self.blank_variant_form
    {
      id: nil, _destroy: false,
      sales_code: "", sku: "", color: "", size: "", ticket_type: "", price: "",
      tax_rate: TaxCalculator::RATES.first,
      image_url: nil, image: nil, remove_image: false,
      product_registry_attributes: {
        id: nil, category: "", weight_grams: "", packing_type: "small", packaging_size: 100,
        artist_ticket: false,
        mail_delivery: false, cool_delivery: false,
        hazardous: false, fragile: false,
        volume_rate: "", low_stock_threshold: "",
        default_supplier_id: "", coupon: false, subscription_delivery: false, insert_item: false
      }
    }
  end

  def base
    {
      id: @product.id,
      code: @product.code,
      name: @product.name,
      product_plan_id: @product.product_plan_id,
      product_plan_label: @product.product_plan&.label,
      venue_id: @product.venue_id,
      venue_label: @product.venue&.label,
      orderable: @product.orderable_on?,
      variants: @product.product_variants.map { |variant| variant_base(variant) }
    }
  end

  # 編集フォーム用。未設定の任意項目は入力欄の空文字として渡す
  def form
    {
      id: @product.id,
      code: @product.code,
      name: @product.name,
      product_plan_id: @product.product_plan_id || "",
      venue_id: @product.venue_id || "",
      product_variants_attributes: @product.product_variants.map do |variant|
        variant_form(variant)
      end
    }
  end

  private

  def variant_base(variant)
    registry = variant.product_registry
    {
      id: variant.id,
      sales_code: variant.sales_code,
      sku: variant.sku,
      color: variant.color,
      size: variant.size,
      ticket_type: variant.ticket_type,
      ticket_product: variant.ticket_product?,
      price: variant.price,
      tax_rate: variant.tax_rate,
      category: registry.category,
      weight_grams: registry.weight_grams,
      packing_type: registry.packing_type,
      packing_label: registry.packing_label,
      packaging_size: registry.packaging_size,
      mail_delivery: registry.mail_delivery,
      cool_delivery: registry.cool_delivery,
      fragile: registry.fragile,
      hazardous: registry.hazardous,
      artist_ticket: registry.artist_ticket,
      handling_badges: registry.handling_badges,
      volume_rate: registry.volume_rate,
      low_stock_threshold: registry.low_stock_threshold,
      default_supplier_id: registry.default_supplier_id,
      default_supplier_label: registry.default_supplier&.label,
      coupon: registry.coupon,
      subscription_delivery: registry.subscription_delivery,
      insert_item: registry.insert_item,
      units_per_box: registry.units_per_box,
      image_url: variant.image_path,
      orderable: variant.orderable_on?
    }
  end

  def variant_form(variant)
    registry = variant.product_registry
    variant_base(variant).merge(
      _destroy: false,
      color: variant.color || "",
      size: variant.size || "",
      ticket_type: variant.ticket_type || "",
      price: variant.price || "",
      image: nil,
      remove_image: false,
      product_registry_attributes: {
        id: registry.id,
        category: registry.category,
        weight_grams: registry.weight_grams,
        packing_type: registry.packing_type,
        packaging_size: registry.packaging_size,
        artist_ticket: registry.artist_ticket,
        mail_delivery: registry.mail_delivery,
        cool_delivery: registry.cool_delivery,
        hazardous: registry.hazardous,
        fragile: registry.fragile,
        volume_rate: registry.volume_rate || "",
        low_stock_threshold: registry.low_stock_threshold || "",
        default_supplier_id: registry.default_supplier_id || "",
        coupon: registry.coupon,
        subscription_delivery: registry.subscription_delivery,
        insert_item: registry.insert_item
      }
    )
  end
end
