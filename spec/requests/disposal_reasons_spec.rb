# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Disposal reasons CRUD" do
  it "index lists the seeded reasons" do
    get disposal_reasons_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("expired")
    expect(response.body).to include("期限切れ")
    expect(response.body).to include("damaged")
    expect(response.body).to include("破損")
  end

  it "index filters by code and name" do
    get disposal_reasons_path, params: { code: "dam" }
    expect(response.body).to include("damaged")
    expect(response.body).not_to include("期限切れ")

    get disposal_reasons_path, params: { name: "期限" }
    expect(response.body).to include("expired")
    expect(response.body).not_to include("破損")
  end

  it "creates a reason with valid params" do
    expect {
      post disposal_reasons_path, params: { disposal_reason: { code: "lost", name: "紛失" } }
    }.to change { DisposalReason.count }.by(1)
    expect(response).to redirect_to(disposal_reasons_path)
  end

  it "rejects a duplicate code" do
    expect {
      post disposal_reasons_path, params: { disposal_reason: { code: "expired", name: "重複" } }
    }.not_to change { DisposalReason.count }
  end

  it "updates the name but not the code" do
    reason = disposal_reasons(:damaged)
    patch disposal_reason_path(reason), params: { disposal_reason: { code: "changed", name: "破損・水濡れ" } }
    expect(response).to redirect_to(disposal_reasons_path)
    reason.reload
    expect(reason.code).to eq("damaged")
    expect(reason.name).to eq("破損・水濡れ")
  end

  it "destroys an unused reason but not one with disposal history" do
    reason = DisposalReason.create!(code: "lost", name: "紛失")
    expect {
      delete disposal_reason_path(reason)
    }.to change { DisposalReason.count }.by(-1)

    StockDisposal.create!(stock: stocks(:a_001), disposal_reason: disposal_reasons(:damaged), quantity: 1)
    expect {
      delete disposal_reason_path(disposal_reasons(:damaged))
    }.not_to change { DisposalReason.count }
  end
end
