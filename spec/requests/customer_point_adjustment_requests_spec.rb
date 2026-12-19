# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Customer point adjustment requests" do
  let(:customer) { customers(:cus_one) }

  def create_request(approver:, points: "20", direction: "increase")
    post customer_point_adjustment_path(customer), params: {
      point_adjustment: {
        direction: direction,
        points: points,
        reason: "キャンペーン特典",
        approver_id: approver.id
      }
    }
    PointAdjustmentRequest.order(:id).last
  end

  def user(email)
    create_user_with_screens(
      %w[customers point_adjustment_requests],
      email: email,
      role_name: "担当者 #{email}"
    )
  end

  it "submits a request without changing the balance or point ledger" do
    requester = user("point-requester@example.com")
    approver = user("point-approver@example.com")
    sign_in_as(requester)

    transaction_count = PointTransaction.count
    expect {
      create_request(approver: approver)
    }.to change(PointAdjustmentRequest, :count).by(1)
    expect(PointTransaction.count).to eq(transaction_count)

    request = PointAdjustmentRequest.order(:id).last
    expect(response).to redirect_to(point_adjustment_request_path(request))
    expect(request).to have_attributes(
      customer: customer,
      requester: requester,
      approver: approver,
      direction: "increase",
      points: 20,
      reason: "キャンペーン特典",
      status: "pending"
    )
    expect(customer.reload.point_balance).to eq(91)
  end

  it "applies a request exactly once when its named approver approves it" do
    requester = user("point-requester@example.com")
    approver = user("point-approver@example.com")
    sign_in_as(requester)
    request = create_request(approver: approver)
    sign_in_as(approver)

    expect {
      post approve_point_adjustment_request_path(request)
    }.to change(PointTransaction, :count).by(1)
      .and change { customer.reload.point_balance }.from(91).to(111)

    expect(response).to redirect_to(point_adjustment_request_path(request))
    expect(request.reload).to be_approved
    expect(request.decided_at).to be_present
    expect(request.customer.point_transactions.first).to have_attributes(
      kind: "manual_increase",
      points: 20,
      reason: "キャンペーン特典"
    )

    expect {
      post approve_point_adjustment_request_path(request)
    }.not_to change(PointTransaction, :count)
    expect(request.reload).to be_approved
  end

  it "rejects a request with an optional reason without changing the balance" do
    requester = user("point-requester@example.com")
    approver = user("point-approver@example.com")
    sign_in_as(requester)
    request = create_request(approver: approver)
    sign_in_as(approver)

    expect {
      post reject_point_adjustment_request_path(request),
           params: { point_adjustment_request: { decision_reason: "対象外のため" } }
    }.not_to change(PointTransaction, :count)

    expect(request.reload).to have_attributes(
      status: "rejected",
      decision_reason: "対象外のため"
    )
    expect(customer.reload.point_balance).to eq(91)
  end

  it "applies approved decreases using the existing balance validation" do
    requester = user("point-requester@example.com")
    approver = user("point-approver@example.com")
    sign_in_as(requester)
    request = create_request(approver: approver, points: "10", direction: "decrease")
    sign_in_as(approver)

    expect {
      post approve_point_adjustment_request_path(request)
    }.to change(PointTransaction, :count).by(1)
      .and change { customer.reload.point_balance }.from(91).to(81)

    expect(request.reload).to be_approved
    expect(request.customer.point_transactions.first.kind).to eq("manual_decrease")
  end

  it "does not allow the requester to appoint themselves as approver" do
    requester = user("point-requester@example.com")
    sign_in_as(requester)

    expect {
      post customer_point_adjustment_path(customer), params: {
        point_adjustment: {
          direction: "increase",
          points: "20",
          approver_id: requester.id
        }
      }
    }.not_to change(PointAdjustmentRequest, :count)

    expect(response.location).to include(new_customer_point_adjustment_path(customer))
    follow_redirect!
    expect(inertia_props.fetch("errors").fetch("approver").join)
      .to include("申請者と別のユーザーを指定してください")
  end

  it "shows requests assigned to or created by the current user" do
    requester = user("point-requester@example.com")
    approver = user("point-approver@example.com")
    sign_in_as(requester)
    request = create_request(approver: approver)

    get point_adjustment_requests_path
    expect(inertia_props.fetch("requests").pluck("id")).to include(request.id)

    sign_in_as(approver)
    get point_adjustment_requests_path
    expect(inertia_props.fetch("requests").pluck("id")).to include(request.id)
  end
end
