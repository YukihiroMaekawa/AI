# frozen_string_literal: true

class ProductsController < ApplicationController
  include MasterCrud

  master_crud Product,
              permitted: %i[code name category weight_grams packing_type
                            mail_delivery cool_delivery fragile hazardous volume_rate
                            low_stock_threshold default_supplier_id price tax_rate coupon],
              immutable: %i[code]

  def index
    scope = Product.includes(:default_supplier).search(**filter_params_for(Product))
    render_paginated_master_index("products/index", :products, scope) do |products|
      products.map { |product| ProductSerializer.new(product).base }
    end
  end

  def new
    render inertia: "products/new", props: {
      product: { code: "", name: "", category: "", weight_grams: "", packing_type: "small",
                 mail_delivery: false, cool_delivery: false, fragile: false, hazardous: false,
                 volume_rate: "", low_stock_threshold: "", default_supplier_id: "",
                 price: "", tax_rate: TaxCalculator::RATES.first, coupon: false },
      packing_types: Product.packing_type_options,
      tax_rates: Product.tax_rate_options,
      suppliers: Supplier.labeled_options,
      units_per_box: nil
    }
  end

  def edit
    product = Product.find(params[:id])
    render inertia: "products/edit", props: {
      product: ProductSerializer.new(product).form,
      packing_types: Product.packing_type_options,
      tax_rates: Product.tax_rate_options,
      suppliers: Supplier.labeled_options,
      # フォームの補足表示用（保存済みの容積率から導いた値。計算はサーバー側だけが持つ）
      units_per_box: product.units_per_box
    }
  end
end
