# frozen_string_literal: true

class ProductsController < ApplicationController
  def index
    scope = Product.search(code: params[:code], name: params[:name], category: params[:category])
    products, pagination = paginate(scope)

    render inertia: {
      products: products.map { |product| serialize(product) },
      pagination: pagination,
      filters: { code: params[:code] || "", name: params[:name] || "", category: params[:category] || "" }
    }
  end

  def new
    render inertia: {
      product: { code: "", name: "", category: "", weight_grams: "", packing_type: "small",
                 mail_delivery: false, cool_delivery: false, volume_rate: "" },
      packing_types: Product.packing_type_options
    }
  end

  def create
    product = Product.new(product_params)
    if product.save
      redirect_to products_path
    else
      redirect_to new_product_path, inertia: { errors: product.errors.to_hash(true) }
    end
  end

  def edit
    product = Product.find(params[:id])
    render inertia: {
      product: serialize(product).merge(volume_rate: product.volume_rate || ""),
      packing_types: Product.packing_type_options
    }
  end

  def update
    product = Product.find(params[:id])
    if product.update(product_params.except(:code))
      redirect_to products_path
    else
      redirect_to edit_product_path(product), inertia: { errors: product.errors.to_hash(true) }
    end
  end

  def destroy
    product = Product.find(params[:id])
    if (defined?(Stock) && Stock.exists?(product_id: product.id)) ||
       (defined?(OrderLine) && OrderLine.exists?(product_id: product.id))
      redirect_to products_path, inertia: { errors: { base: "注文または在庫が存在する商品は削除できません" } }
    else
      product.destroy!
      redirect_to products_path
    end
  end

  private

  def product_params
    params.require(:product).permit(:code, :name, :category, :weight_grams, :packing_type,
                                    :mail_delivery, :cool_delivery, :volume_rate)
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
      volume_rate: product.volume_rate,
      units_per_box: product.units_per_box
    }
  end
end
