# frozen_string_literal: true

class ProductsController < InertiaController
  PER_PAGE = 20

  def index
    scope = Product.order(:code)
    scope = scope.where("code ILIKE ?", "%#{params[:code]}%") if params[:code].present?
    scope = scope.where("name ILIKE ?", "%#{params[:name]}%") if params[:name].present?
    scope = scope.where("category ILIKE ?", "%#{params[:category]}%") if params[:category].present?

    total_count = scope.count
    page = [ params[:page].to_i, 1 ].max
    total_pages = [ (total_count / PER_PAGE.to_f).ceil, 1 ].max
    products = scope.offset((page - 1) * PER_PAGE).limit(PER_PAGE)

    render inertia: {
      products: products.map { |product| serialize(product) },
      pagination: { page: page, total_pages: total_pages, total_count: total_count },
      filters: { code: params[:code] || "", name: params[:name] || "", category: params[:category] || "" }
    }
  end

  def new
    render inertia: {
      product: { code: "", name: "", category: "", weight_grams: "", packing_type: "small" },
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
      product: serialize(product),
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
       (defined?(Order) && Order.exists?(product_id: product.id))
      redirect_to products_path, inertia: { errors: { base: "注文または在庫が存在する商品は削除できません" } }
    else
      product.destroy!
      redirect_to products_path
    end
  end

  private

  def product_params
    params.require(:product).permit(:code, :name, :category, :weight_grams, :packing_type)
  end

  def serialize(product)
    {
      id: product.id,
      code: product.code,
      name: product.name,
      category: product.category,
      weight_grams: product.weight_grams,
      packing_type: product.packing_type,
      packing_label: product.packing_label
    }
  end
end
