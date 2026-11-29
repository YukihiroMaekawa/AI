# frozen_string_literal: true

class StocksController < InertiaController
  def index
    stocks = Stock.includes(product: [], shelf: :location)
               .joins(product: [], shelf: :location)
               .order("products.code", "locations.code", "shelves.code")
    stocks = stocks.where("products.code ILIKE ?", "%#{params[:code]}%") if params[:code].present?
    stocks = stocks.where("products.name ILIKE ?", "%#{params[:name]}%") if params[:name].present?
    stocks = stocks.where(locations: { id: params[:location_id] }) if params[:location_id].present?

    groups = stocks.group_by(&:product).map do |product, product_stocks|
      {
        product: { id: product.id, code: product.code, name: product.name },
        total_quantity: product_stocks.sum(&:quantity),
        stocks: product_stocks.map { |stock|
          {
            id: stock.id,
            location_label: "#{stock.shelf.location.code} #{stock.shelf.location.name}",
            shelf_code: stock.shelf.code,
            shelf_name: stock.shelf.name || "",
            quantity: stock.quantity,
            allocated_quantity: stock.allocated_quantity,
            available_quantity: stock.available_quantity
          }
        }
      }
    end

    render inertia: {
      groups: groups,
      locations: Location.order(:code).map { |loc| { id: loc.id, label: loc.label } },
      filters: { code: params[:code] || "", name: params[:name] || "", location_id: params[:location_id] || "" }
    }
  end

  def new
    render inertia: {
      stock: { product_id: "", shelf_id: "", quantity: 0 },
      products: Product.order(:code).map { |p| { id: p.id, label: "#{p.code} #{p.name}" } },
      shelves: Shelf.includes(:location).joins(:location).order("locations.code", :code)
                 .map { |s| { id: s.id, label: s.full_label } }
    }
  end

  def create
    stock = Stock.new(stock_params)
    if stock.save
      redirect_to stocks_path
    else
      redirect_to new_stock_path, inertia: { errors: stock.errors.to_hash(true) }
    end
  end

  def edit
    stock = Stock.includes(product: [], shelf: :location).find(params[:id])
    render inertia: {
      stock: {
        id: stock.id,
        product_label: "#{stock.product.code} #{stock.product.name}",
        shelf_label: stock.shelf.full_label,
        quantity: stock.quantity
      }
    }
  end

  def update
    stock = Stock.find(params[:id])
    if stock.update(quantity: params.require(:stock)[:quantity])
      redirect_to stocks_path
    else
      redirect_to edit_stock_path(stock), inertia: { errors: stock.errors.to_hash(true) }
    end
  end

  def destroy
    Stock.find(params[:id]).destroy!
    redirect_to stocks_path
  end

  private

  def stock_params
    params.require(:stock).permit(:product_id, :shelf_id, :quantity)
  end
end
