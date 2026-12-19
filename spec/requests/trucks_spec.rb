# frozen_string_literal: true

require "rails_helper"
require "tempfile"

RSpec.describe "Trucks CRUD" do
  let(:warehouse) { warehouses(:main) }
  let(:valid_params) do
    {
      vehicle_number: "TR-001",
      registration_number: "品川 500 あ 1234",
      vehicle_type: "2t",
      capacity: "2000",
      warehouse_id: warehouse.id,
      status: "active",
      inspection_due_on: "2027-12-31"
    }
  end

  it "renders index and form pages with server-provided options and labels" do
    truck = Truck.create!(valid_params)

    get trucks_path
    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("trucks/index")
    expect(inertia_props.fetch("trucks").first).to include(
      "vehicle_number" => truck.vehicle_number,
      "warehouse_label" => warehouse.label,
      "status_label" => "稼働中"
    )
    expect(inertia_props.fetch("statuses")).to include(
      a_hash_including("value" => "maintenance", "label" => "整備中")
    )

    get new_truck_path
    expect(inertia_component).to eq("trucks/new")
    expect(inertia_props.fetch("truck")).to include("vehicle_number" => "", "photo" => nil)

    get edit_truck_path(truck)
    expect(inertia_component).to eq("trucks/edit")
    expect(inertia_props.fetch("truck")).to include(
      "id" => truck.id, "vehicle_number" => truck.vehicle_number
    )
  end

  it "filters by status and warehouse" do
    Truck.create!(valid_params)
    Truck.create!(valid_params.merge(
      vehicle_number: "TR-002", warehouse_id: warehouses(:sub).id, status: "maintenance"
    ))

    get trucks_path, params: { status: "active", warehouse_id: warehouse.id }

    expect(inertia_props.fetch("trucks").map { |truck| truck["vehicle_number"] }).to eq(["TR-001"])
  end

  it "calculates the maximum number of boxes by packaging size" do
    truck = Truck.new(capacity: 380)

    expect(truck.maximum_boxes_by_packaging_size).to eq(200 => 1, 100 => 1, 80 => 1)
    expect(truck.maximum_box_count).to eq(3)
  end

  it "creates a truck with an uploaded photo" do
    photo = Rack::Test::UploadedFile.new(
      Rails.root.join("spec/fixtures/files/product.png"), "image/png"
    )

    expect {
      post trucks_path, params: { truck: valid_params.merge(photo: photo) }
    }.to change(Truck, :count).by(1)

    truck = Truck.find_by!(vehicle_number: "TR-001")
    expect(response).to redirect_to(trucks_path)
    expect(truck.photo).to be_attached
    expect(AuditLog.where(feature: "trucks", subject_label: "トラック TR-001")).to be_present
  end

  it "rejects duplicate vehicle numbers and unsupported photo formats" do
    Truck.create!(valid_params)
    expect {
      post trucks_path, params: { truck: valid_params.merge(vehicle_type: "3t") }
    }.not_to change(Truck, :count)

    unsupported_photo = Rack::Test::UploadedFile.new(
      Rails.root.join("spec/fixtures/files/not-image.txt"), "text/plain"
    )
    expect {
      post trucks_path,
           params: { truck: valid_params.merge(vehicle_number: "TR-003", photo: unsupported_photo) }
    }.not_to change(Truck, :count)
  end

  it "applies the same photo type and size limits as product images" do
    expect(Truck::PHOTO_CONTENT_TYPES).to eq(ProductVariant::IMAGE_CONTENT_TYPES)
    expect(Truck::PHOTO_MAX_BYTE_SIZE).to eq(ProductVariant::IMAGE_MAX_BYTE_SIZE)

    Tempfile.create(["oversized-truck-photo", ".png"]) do |file|
      file.write("0" * (Truck::PHOTO_MAX_BYTE_SIZE + 1))
      file.flush
      oversized_photo = Rack::Test::UploadedFile.new(file.path, "image/png")

      expect {
        post trucks_path,
             params: { truck: valid_params.merge(vehicle_number: "TR-004", photo: oversized_photo) }
      }.not_to change(Truck, :count)
    end
  end

  it "updates editable fields without changing the vehicle number and deletes the truck" do
    photo = Rack::Test::UploadedFile.new(
      Rails.root.join("spec/fixtures/files/product.png"), "image/png"
    )
    truck = Truck.create!(valid_params.merge(photo: photo))

    patch truck_path(truck),
          params: { truck: valid_params.merge(vehicle_number: "CHANGED", status: "maintenance") }
    expect(response).to redirect_to(trucks_path)
    expect(truck.reload.vehicle_number).to eq("TR-001")
    expect(truck.status).to eq("maintenance")
    expect(truck.photo).to be_attached

    expect { delete truck_path(truck) }.to change(Truck, :count).by(-1)
  end
end
