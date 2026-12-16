# frozen_string_literal: true

class ProductsController < ApplicationController
  include MasterCrud

  REGISTRY_FIELDS = %i[id category weight_grams packing_type mail_delivery
                       cool_delivery hazardous fragile volume_rate
                       low_stock_threshold default_supplier_id coupon].freeze
  VARIANT_FIELDS = [
    :id, :_destroy, :sales_code, :sku, :color, :size, :price, :tax_rate,
    :image, :remove_image,
    { product_registry_attributes: REGISTRY_FIELDS }
  ].freeze
  # フォーム項目の正。permit（master_crud）はネストした特性・戸籍まで含める
  FORM_FIELDS = [
    :code, :name, :product_plan_id,
    { product_variants_attributes: VARIANT_FIELDS }
  ].freeze
  WRAP_FIELDS = %i[code name product_plan_id product_variants_attributes].freeze

  # 画像アップロード時は multipart になるため、JSON と同じく
  # product 配下へ包む（既定の wrap は JSON のみ）
  wrap_parameters :product, include: WRAP_FIELDS, format: %i[json multipart_form]

  master_crud Product, permitted: FORM_FIELDS, immutable: %i[code]

  def index
    scope = Product.with_variants.search(**filter_params_for(Product))
    render_paginated_master_index("products/index", :products, scope) do |products|
      products.map { |product| ProductSerializer.new(product).base }
    end
  end

  def new
    render inertia: "products/new", props: form_props(ProductSerializer.blank_form)
  end

  def edit
    product = Product.with_variants.find(params[:id])
    render inertia: "products/edit", props: form_props(ProductSerializer.new(product).form)
  end

  private

  def form_props(product)
    {
      product: product,
      blank_variant: ProductSerializer.blank_variant_form,
      packing_types: ProductRegistry.packing_type_options,
      tax_rates: ProductVariant.tax_rate_options,
      suppliers: Supplier.labeled_options,
      product_plans: ProductPlan.labeled_options,
      image_accept: ProductVariant::IMAGE_CONTENT_TYPES.join(","),
      box_capacity: Shipping::BoxCapacity::CAPACITY
    }
  end
end
