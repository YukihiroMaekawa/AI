# frozen_string_literal: true

class ShelvesController < ApplicationController
  def index
    scope = Shelf.ordered.in_location(params[:location_id])
    render inertia: {
      shelves: scope.map { |shelf| serialize(shelf) },
      locations: Location.labeled_options,
      filters: { location_id: params[:location_id] || "" }
    }
  end

  # 棚QRラベルの表示・印刷用ページ（検品で棚に貼るQRを確認する）
  def qr_labels
    shelves = Shelf.ordered.includes(location: :warehouse)
    render inertia: {
      shelves: shelves.map { |shelf|
        {
          id: shelf.id,
          warehouse_label: "#{shelf.location.warehouse.code} #{shelf.location.warehouse.name}",
          location_label: shelf.location.label,
          code: shelf.code,
          name: shelf.name || "",
          qr_payload: shelf.qr_payload,
          qr_svg: RQRCode::QRCode.new(shelf.qr_payload).as_svg(
            color: "000", shape_rendering: "crispEdges", module_size: 4,
            standalone: true, use_path: true
          )
        }
      }
    }
  end

  def new
    render inertia: {
      shelf: { location_id: "", code: "", name: "" },
      locations: Location.labeled_options
    }
  end

  def create
    shelf = Shelf.new(shelf_params)
    if shelf.save
      redirect_to shelves_path
    else
      redirect_to new_shelf_path, inertia: { errors: shelf.errors.to_hash(true) }
    end
  end

  def edit
    shelf = Shelf.find(params[:id])
    render inertia: {
      shelf: serialize(shelf),
      locations: Location.labeled_options
    }
  end

  def update
    shelf = Shelf.find(params[:id])
    if shelf.update(shelf_params.except(:code, :location_id))
      redirect_to shelves_path
    else
      redirect_to edit_shelf_path(shelf), inertia: { errors: shelf.errors.to_hash(true) }
    end
  end

  def destroy
    shelf = Shelf.find(params[:id])
    if defined?(Stock) && Stock.exists?(shelf_id: shelf.id)
      redirect_to shelves_path, inertia: { errors: { base: "在庫が存在する棚は削除できません" } }
    else
      shelf.destroy!
      redirect_to shelves_path
    end
  end

  private

  def shelf_params
    params.require(:shelf).permit(:location_id, :code, :name)
  end

  def serialize(shelf)
    {
      id: shelf.id,
      location_id: shelf.location_id,
      location_label: shelf.location.label,
      code: shelf.code,
      name: shelf.name || ""
    }
  end
end
