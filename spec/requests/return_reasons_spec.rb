# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Return reasons CRUD" do
  it "index lists the master reasons" do
    get return_reasons_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("defective")
    expect(response.body).to include("不良品")
    expect(response.body).to include("customer")
    expect(response.body).to include("顧客都合")
  end

  it "index filters by code and name" do
    get return_reasons_path, params: { code: "wrong" }
    expect(inertia_prop_values("return_reasons", "code")).to eq(%w[wrong_delivery])

    get return_reasons_path, params: { name: "配送" }
    # 誤配送・配送破損の両方に一致する
    expect(inertia_prop_values("return_reasons", "code")).to eq(%w[transit_damage wrong_delivery])
  end

  it "creates a reason with valid params" do
    expect {
      post return_reasons_path, params: { return_reason: { code: "refused", name: "受取拒否" } }
    }.to change { ReturnReason.count }.by(1)
    expect(response).to redirect_to(return_reasons_path)
  end

  it "rejects a duplicate code" do
    expect {
      post return_reasons_path, params: { return_reason: { code: "defective", name: "重複" } }
    }.not_to change { ReturnReason.count }
  end

  it "updates the name but not the code" do
    reason = return_reasons(:customer)
    patch return_reason_path(reason), params: { return_reason: { code: "changed", name: "顧客都合（その他）" } }
    expect(response).to redirect_to(return_reasons_path)
    reason.reload
    expect(reason.code).to eq("customer")
    expect(reason.name).to eq("顧客都合（その他）")
  end

  it "destroys an unused reason but not one with return history" do
    reason = ReturnReason.create!(code: "refused", name: "受取拒否")
    expect {
      delete return_reason_path(reason)
    }.to change { ReturnReason.count }.by(-1)

    order = create_packed_order(order_number: "ORD-RR-001", product: products(:one),
                                quantity: 5, inspect: true)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))
    expect {
      delete return_reason_path(return_reasons(:defective))
    }.not_to change { ReturnReason.count }
  end
end
