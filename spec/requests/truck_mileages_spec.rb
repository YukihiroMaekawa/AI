# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Truck mileages", type: :request do
  let(:truck) do
    Truck.create!(
      vehicle_number: "MILE-001",
      registration_number: "品川 500 あ 9876",
      vehicle_type: "2t",
      capacity: 2000,
      warehouse: warehouses(:main),
      status: "active",
      inspection_due_on: Date.current + 1.year
    )
  end

  it "initializes cumulative mileage and shows it in the truck master" do
    post initialize_truck_mileage_path, params: { truck_id: truck.id, distance_km: "12000" }

    expect(response).to redirect_to(truck_mileages_path(truck_id: truck.id))
    expect(truck.mileage_entries.sole).to have_attributes(
      entry_type: "initial",
      distance_km: BigDecimal("12000")
    )
    expect(AuditLog.where(feature: "truck_mileages", subject_type: "TruckMileageEntry")).to be_present

    get trucks_path

    expect(inertia_props.fetch("trucks").first).to include(
      "vehicle_number" => truck.vehicle_number,
      "cumulative_mileage_km" => 12_000
    )
  end

  it "synchronizes a daily GPS distance once and records manual corrections" do
    travel_to Time.zone.local(2026, 12, 19, 12) do
      truck.mileage_entries.create!(
        mileage_date: Date.current,
        entry_type: "initial",
        distance_km: 12_000
      )
      locations = [
        { latitude: 0.0, longitude: 0.0, recorded_at: "2026-12-19T08:00:00Z" },
        { latitude: 0.0, longitude: 1.0, recorded_at: "2026-12-19T09:00:00Z" }
      ]
      history_client = instance_double(TruckTracking::History, enabled?: true, call: locations)
      allow(TruckTracking::History).to receive(:new).and_return(history_client)

      post synchronize_truck_mileage_path,
           params: { truck_id: truck.id, mileage_date: "2026-12-19" }
      post synchronize_truck_mileage_path,
           params: { truck_id: truck.id, mileage_date: "2026-12-19" }
      post adjust_truck_mileage_path, params: {
        truck_id: truck.id,
        mileage_date: "2026-12-19",
        distance_km: "-1.195",
        note: "GPS誤差の補正"
      }

      expect(truck.mileage_entries.where(entry_type: "tracking").count).to eq(1)
      expect(truck.mileage_entries.where(entry_type: "tracking").sole.distance_km)
        .to eq(BigDecimal("111.195"))
      expect(truck.mileage_entries.where(entry_type: "adjustment").sole).to have_attributes(
        distance_km: BigDecimal("-1.195"),
        note: "GPS誤差の補正"
      )

      get truck_mileages_path, params: { month: "2026-12", truck_id: truck.id }

      expect(inertia_props.fetch("monthly_mileages").sole).to include(
        "monthly_distance_km" => 110
      )
      expect(inertia_props.fetch("daily_mileages").sole).to include(
        "distance_km" => 110,
        "mileage_date" => "2026-12-19"
      )
      expect(inertia_props.fetch("entries").map { |entry| entry["entry_type"] })
        .to contain_exactly("initial", "tracking", "adjustment")
    end
  end

  it "rejects corrections that would make cumulative mileage negative" do
    truck.mileage_entries.create!(
      mileage_date: Date.current,
      entry_type: "initial",
      distance_km: 10
    )

    expect {
      post adjust_truck_mileage_path, params: {
        truck_id: truck.id,
        mileage_date: Date.current.iso8601,
        distance_km: -11,
        note: "不正な減算"
      }
    }.not_to change(TruckMileageEntry, :count)
    expect(response).to redirect_to(truck_mileages_path)
  end

  it "rejects corrections without a date" do
    truck.mileage_entries.create!(
      mileage_date: Date.current,
      entry_type: "initial",
      distance_km: 10
    )

    expect {
      post adjust_truck_mileage_path, params: {
        truck_id: truck.id,
        distance_km: 1,
        note: "日付なし"
      }
    }.not_to change(TruckMileageEntry, :count)
    expect(response).to redirect_to(truck_mileages_path)
  end

  it "does not record a zero distance when GPS history has fewer than two samples" do
    truck.mileage_entries.create!(
      mileage_date: Date.current,
      entry_type: "initial",
      distance_km: 10
    )
    history_client = instance_double(
      TruckTracking::History,
      enabled?: true,
      call: [ { latitude: 0.0, longitude: 0.0, recorded_at: Time.current.iso8601 } ]
    )
    allow(TruckTracking::History).to receive(:new).and_return(history_client)

    expect {
      post synchronize_truck_mileage_path,
           params: { truck_id: truck.id, mileage_date: Date.current.iso8601 }
    }.not_to change(TruckMileageEntry, :count)
    expect(response).to redirect_to(truck_mileages_path)
  end

  it "requires the truck mileage screen permission" do
    sign_in_as(create_user_with_screens([]))

    get truck_mileages_path

    expect(response).to have_http_status(:forbidden)
  end
end
