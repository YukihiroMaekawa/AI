# frozen_string_literal: true

class ProductsController < ApplicationController
  def index
    scope = Product.includes(:default_supplier).search(**filter_params_for(Product))
    products, pagination = paginate(scope)

    render inertia: "products/index", props: {
      products: products.map { |product| serialize(product) },
      pagination: pagination,
      filters: filter_params_for(Product)
    }
  end

  def new
    render inertia: "products/new", props: {
      product: { code: "", name: "", category: "", weight_grams: "", packing_type: "small",
                 mail_delivery: false, cool_delivery: false, fragile: false, hazardous: false,
                 volume_rate: "", low_stock_threshold: "", default_supplier_id: "",
                 price: "", tax_rate: TaxCalculator::RATES.first },
      packing_types: Product.packing_type_options,
      tax_rates: Product.tax_rate_options,
      suppliers: Supplier.labeled_options,
      units_per_box: nil
    }
  end

  def create
    product = Product.new(product_params)
    if product.save
      redirect_to products_path
    else
      redirect_with_errors(new_product_path, product)
    end
  end

  def edit
    product = Product.find(params[:id])
    render inertia: "products/edit", props: {
      product: serialize(product).merge(volume_rate: product.volume_rate || "",
                                        low_stock_threshold: product.low_stock_threshold || "",
                                        default_supplier_id: product.default_supplier_id || "",
                                        price: product.price || ""),
      packing_types: Product.packing_type_options,
      tax_rates: Product.tax_rate_options,
      suppliers: Supplier.labeled_options,
      # フォームの補足表示用（保存済みの容積率から導いた値。計算はサーバー側だけが持つ）
      units_per_box: product.units_per_box
    }
  end

  def update
    product = Product.find(params[:id])
    if product.update(product_params.except(:code))
      redirect_to products_path
    else
      redirect_with_errors(edit_product_path(product), product)
    end
  end

  def destroy
    destroy_and_redirect(Product.find(params[:id]), products_path)
  end

  private

  def product_params
    params.require(:product).permit(:code, :name, :category, :weight_grams, :packing_type,
                                    :mail_delivery, :cool_delivery, :fragile, :hazardous, :volume_rate, :low_stock_threshold,
                                    :default_supplier_id, :price, :tax_rate)
  end

  def serialize(product)
    {
      id: product.id,
      code: product.code,
      name: product.name,
      category: product.category,
      weight_grams: product.weight_grams,
      packing_type: product.packing_type,
      packing_label: product.packing_label,
      mail_delivery: product.mail_delivery,
      cool_delivery: product.cool_delivery,
      fragile: product.fragile,
      hazardous: product.hazardous,
      handling_labels: product.handling_labels,
      default_supplier_id: product.default_supplier_id,
      default_supplier_label: product.default_supplier&.label,
      volume_rate: product.volume_rate,
      low_stock_threshold: product.low_stock_threshold,
      price: product.price,
      tax_rate: product.tax_rate,
      units_per_box: product.units_per_box
    }
  end
end
