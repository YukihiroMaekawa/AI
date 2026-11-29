# frozen_string_literal: true

class WarehousesController < ApplicationController
  def index
    warehouses = Warehouse.ordered
                 .left_joins(:locations)
                 .select("warehouses.*, COUNT(locations.id) AS locations_count")
                 .group("warehouses.id")
    render inertia: "warehouses/index", props: {
      warehouses: warehouses.map { |wh|
        { id: wh.id, code: wh.code, name: wh.name, locations_count: wh.locations_count }
      }
    }
  end

  def new
    render inertia: "warehouses/new", props: { warehouse: { code: "", name: "" } }
  end

  def create
    warehouse = Warehouse.new(warehouse_params)
    if warehouse.save
      redirect_to warehouses_path
    else
      redirect_with_errors(new_warehouse_path, warehouse)
    end
  end

  def edit
    warehouse = Warehouse.find(params[:id])
    render inertia: "warehouses/edit", props: { warehouse: { id: warehouse.id, code: warehouse.code, name: warehouse.name } }
  end

  def update
    warehouse = Warehouse.find(params[:id])
    if warehouse.update(warehouse_params.except(:code))
      redirect_to warehouses_path
    else
      redirect_with_errors(edit_warehouse_path(warehouse), warehouse)
    end
  end

  def destroy
    warehouse = Warehouse.find(params[:id])
    if warehouse.destroy
      redirect_to warehouses_path
    else
      redirect_to warehouses_path, inertia: { errors: { base: warehouse.errors[:base].first } }
    end
  end

  private

  def warehouse_params
    params.require(:warehouse).permit(:code, :name)
  end
end
