# frozen_string_literal: true

require "rails_helper"

RSpec.describe DisposalReason do
  it "identifies the expiry reason by its code" do
    expect(disposal_reasons(:expired)).to be_expired
    expect(disposal_reasons(:damaged)).not_to be_expired
    expect(DisposalReason::EXPIRED_CODE).to eq("expired")
  end

  it "requires a unique code and a name" do
    expect(DisposalReason.new(code: "expired", name: "重複")).not_to be_valid
    expect(DisposalReason.new(code: "", name: "x")).not_to be_valid
    expect(DisposalReason.new(code: "lost", name: "")).not_to be_valid
    expect(DisposalReason.new(code: "lost", name: "紛失")).to be_valid
  end

  it "cannot be destroyed while disposal history references it" do
    stock = stocks(:a_001)
    StockDisposal.create!(stock: stock, disposal_reason: disposal_reasons(:damaged), quantity: 1)

    reason = disposal_reasons(:damaged)
    expect(reason.destroy).to be(false)
    expect(reason.errors[:base]).to include("廃棄履歴が存在する廃棄理由は削除できません")
  end

  it "searches by code and name" do
    expect(DisposalReason.search(code: "exp")).to eq([ disposal_reasons(:expired) ])
    expect(DisposalReason.search(name: "破")).to eq([ disposal_reasons(:damaged) ])
    expect(DisposalReason.search).to eq([ disposal_reasons(:damaged), disposal_reasons(:expired) ])
  end
end
