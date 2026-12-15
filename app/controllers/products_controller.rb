# frozen_string_literal: true

class ProductsController < ApplicationController
  include MasterCrud

  # フォームは平坦に送る。画像アップロード時は multipart になるため、
  # JSON と同じく product 配下へ包む（既定の wrap は JSON のみ）
  wrap_parameters :product,
                  include: %i[code name category weight_grams packing_type
                              mail_delivery cool_delivery fragile hazardous volume_rate
                              low_stock_threshold default_supplier_id price tax_rate coupon
                              product_plan_id sales_code color size image remove_image],
                  format: %i[json multipart_form]

  master_crud Product,
              permitted: %i[code name category weight_grams packing_type
                            mail_delivery cool_delivery fragile hazardous volume_rate
                            low_stock_threshold default_supplier_id price tax_rate coupon
                            product_plan_id sales_code color size image remove_image],
              immutable: %i[code]

  def index
    scope = Product.with_attached_image.includes(:default_supplier, :product_plan, product_variants: :product_registry)
                   .search(**filter_params_for(Product))
    render_paginated_master_index("products/index", :products, scope) do |products|
      products.map { |product| ProductSerializer.new(product).base }
    end
  end

  def new
    render inertia: "products/new", props: {
      product: { code: "", name: "", category: "", weight_grams: "", packing_type: "small",
                 mail_delivery: false, cool_delivery: false, fragile: false, hazardous: false,
                 volume_rate: "", low_stock_threshold: "", default_supplier_id: "",
                 price: "", tax_rate: TaxCalculator::RATES.first, coupon: false,
                 product_plan_id: "", sales_code: "", color: "", size: "",
                 image_url: nil, image: nil, remove_image: false },
      packing_types: Product.packing_type_options,
      tax_rates: Product.tax_rate_options,
      suppliers: Supplier.labeled_options,
      product_plans: ProductPlan.labeled_options,
      units_per_box: nil,
      image_accept: Product::IMAGE_CONTENT_TYPES.join(","),
      box_capacity: Shipping::BoxCapacity::CAPACITY
    }
  end

  def edit
    product = Product.find(params[:id])
    render inertia: "products/edit", props: {
      product: ProductSerializer.new(product).form,
      packing_types: Product.packing_type_options,
      tax_rates: Product.tax_rate_options,
      suppliers: Supplier.labeled_options,
      product_plans: ProductPlan.labeled_options,
      # フォームの補足表示用（保存済みの容積率から導いた値。計算はサーバー側だけが持つ）
      units_per_box: product.units_per_box,
      image_accept: Product::IMAGE_CONTENT_TYPES.join(","),
      box_capacity: Shipping::BoxCapacity::CAPACITY
    }
  end
end
