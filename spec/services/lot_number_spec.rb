# frozen_string_literal: true

require "rails_helper"

RSpec.describe LotNumber do
  it "builds the number from the creation date and the stock id" do
    stock = stocks(:a_001)

    expect(LotNumber.for_stock(stock))
      .to eq("LOT-#{stock.created_at.strftime('%Y%m%d')}-#{format('%06d', stock.id % 1_000_000)}")
  end

  it "pads the id to six digits and truncates beyond six digits" do
    stock = Stock.new(id: 42, created_at: Time.zone.local(2027, 3, 5))
    expect(LotNumber.for_stock(stock)).to eq("LOT-20270305-000042")

    stock = Stock.new(id: 1_234_567, created_at: Time.zone.local(2027, 3, 5))
    expect(LotNumber.for_stock(stock)).to eq("LOT-20270305-234567")
  end
end
