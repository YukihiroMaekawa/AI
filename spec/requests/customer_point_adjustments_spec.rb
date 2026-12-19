# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Customer point adjustments" do
  let(:customer) { customers(:cus_one) }
  let(:approver) { create_admin_user(email: "point-approver@example.com") }

  def post_adjustment(params)
    post customer_point_adjustment_path(customer), params: {
      point_adjustment: params.merge(approver_id: approver.id)
    }
  end

  it "submits an increase request without changing the balance or point ledger" do
    transaction_count = PointTransaction.count

    expect {
      post_adjustment(direction: "increase", points: "100", reason: "キャンペーン特典")
    }.to change(PointAdjustmentRequest, :count).by(1)

    request = PointAdjustmentRequest.order(:id).last
    expect(response).to redirect_to(point_adjustment_request_path(request))
    expect(request).to have_attributes(
      customer: customer,
      requester: User.find_by!(email: "admin@example.com"),
      approver: approver,
      direction: "increase",
      points: 100,
      reason: "キャンペーン特典",
      status: "pending"
    )
    expect(customer.reload.point_balance).to eq(91)
    expect(PointTransaction.count).to eq(transaction_count)
  end

  it "submits decrease requests for approval without applying them" do
    expect {
      post_adjustment(direction: "decrease", points: "91", reason: "誤付与の取消")
    }.to change(PointAdjustmentRequest, :count).by(1)

    expect(PointAdjustmentRequest.order(:id).last).to have_attributes(
      direction: "decrease",
      points: 91,
      status: "pending"
    )
    expect(customer.reload.point_balance).to eq(91)
  end

  it "rejects zero, negative, decimal and non-numeric points" do
    %w[0 -1 1.5 abc].each do |points|
      expect {
        post_adjustment(direction: "increase", points: points)
      }.not_to change(PointAdjustmentRequest, :count)
      expect(response).to have_http_status(:redirect)
    end
    expect(customer.reload.point_balance).to eq(91)
  end

  it "rejects an unknown direction" do
    expect {
      post_adjustment(direction: "up", points: "10")
    }.not_to change(PointAdjustmentRequest, :count)
    expect(response).to have_http_status(:redirect)
    expect(customer.reload.point_balance).to eq(91)
  end

  it "shows pending requests in customer details" do
    post_adjustment(direction: "increase", points: "100", reason: "キャンペーン特典")
    request = PointAdjustmentRequest.order(:id).last

    get customer_path(customer)

    pending = inertia_props.fetch("pending_point_adjustment_requests").first
    expect(pending).to include(
      "id" => request.id,
      "direction_label" => "増やす",
      "points" => 100,
      "requester_name" => "管理者",
      "approver_name" => "管理者"
    )
  end

  it "records the request in the audit log under the customers feature" do
    post_adjustment(direction: "increase", points: "100", reason: "キャンペーン特典")

    request = PointAdjustmentRequest.order(:id).last
    log = AuditLog.find_by(subject_type: "PointAdjustmentRequest", subject_id: request.id,
                           action: "created")
    expect(log).to be_present
    expect(log.feature).to eq("customers")
  end

  it "returns 404 for an unknown customer" do
    post customer_point_adjustment_path(customer_id: 0),
         params: { point_adjustment: { direction: "increase", points: "10" } }
    expect(response).to have_http_status(:not_found)
  end
end
