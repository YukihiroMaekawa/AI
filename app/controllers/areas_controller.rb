# frozen_string_literal: true

class AreasController < ApplicationController
  include MasterCrud

  master_crud Area,
              permitted: [ :name, { area_components_attributes: %i[id prefecture municipality _destroy] } ]

  def index
    page_areas, pagination = paginate(Area.ordered.includes(:area_components))
    render inertia: "areas/index", props: {
      pagination: pagination,
      areas: page_areas.map { |area|
        { id: area.id, name: area.name, components: area.component_labels }
      }
    }
  end

  def new
    render inertia: "areas/new", props: {
      area: { name: "", area_components_attributes: [ { prefecture: "", municipality: "" } ] }
    }
  end

  def edit
    area = Area.includes(:area_components).find(params[:id])
    render inertia: "areas/edit", props: {
      area: {
        id: area.id, name: area.name,
        area_components_attributes: area.area_components.map { |component|
          { id: component.id, prefecture: component.prefecture, municipality: component.municipality || "" }
        }
      }
    }
  end
end
