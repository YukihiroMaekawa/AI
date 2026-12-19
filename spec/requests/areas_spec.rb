# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Areas" do
  it "renders the area index and blank form" do
    get areas_path
    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("areas/index")

    get new_area_path
    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("areas/new")
    expect(inertia_props.fetch("area").fetch("area_components_attributes")).to be_present
  end

  it "creates an area with prefecture and municipality components" do
    expect {
      post areas_path, params: {
        area: {
          name: "東京東部",
          area_components_attributes: [
            { prefecture: "東京都", municipality: "足立区" },
            { prefecture: "埼玉県", municipality: "" }
          ]
        }
      }
    }.to change(Area, :count).by(1).and change(AreaComponent, :count).by(2)

    expect(response).to redirect_to(areas_path)
    expect(Area.find_by!(name: "東京東部").component_labels).to contain_exactly("東京都足立区", "埼玉県")
  end

  it "updates an area and removes a location component" do
    area = Area.create!(
      name: "東京東部",
      area_components_attributes: [
        { prefecture: "東京都", municipality: "足立区" },
        { prefecture: "埼玉県" }
      ]
    )
    removed_component = area.area_components.find_by!(prefecture: "埼玉県")

    patch area_path(area), params: {
      area: {
        name: "首都圏東部",
        area_components_attributes: [
          { id: area.area_components.first.id, prefecture: "東京都", municipality: "葛飾区" },
          { id: removed_component.id, _destroy: "1" }
        ]
      }
    }

    expect(response).to redirect_to(areas_path)
    expect(area.reload.name).to eq("首都圏東部")
    expect(area.component_labels).to eq([ "東京都葛飾区" ])
  end

  it "deletes an unassigned area" do
    area = Area.create!(
      name: "東京",
      area_components_attributes: [ { prefecture: "東京都" } ]
    )

    expect { delete area_path(area) }.to change(Area, :count).by(-1)
    expect(response).to redirect_to(areas_path)
  end

  it "prevents deleting an area assigned to a warehouse" do
    area = Area.create!(
      name: "東京",
      area_components_attributes: [ { prefecture: "東京都" } ]
    )
    warehouses(:sub).areas << area

    expect { delete area_path(area) }.not_to change(Area, :count)
    expect(response).to redirect_to(areas_path)
  end

  it "includes the matching delivery area in the order list" do
    Area.create!(
      name: "東京東部",
      area_components_attributes: [ { prefecture: "東京都", municipality: "足立区" } ]
    )
    Area.create!(
      name: "東京都全域",
      area_components_attributes: [ { prefecture: "東京都" } ]
    )
    orders(:ord_001).update!(recipient_address: "東京都足立区千住1-1-1")

    get orders_path

    order = inertia_props.fetch("orders").find { |item| item["id"] == orders(:ord_001).id }
    expect(order.fetch("delivery_area_labels")).to eq([ "東京東部" ])
  end
end
