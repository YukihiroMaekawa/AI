# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockSerializer do
  it "as_json computes available quantity from the stock columns" do
    stock = stocks(:a_001) # quantity 10
    stock.update!(allocated_quantity: 4)
    json = StockSerializer.new(stock).as_json
    expect(json[:id]).to eq(stock.id)
    expect(json[:location_label]).to eq("A001 第1倉庫")
    expect(json[:shelf_code]).to eq("001")
    expect(json[:shelf_name]).to eq("上段")
    expect(json[:quantity]).to eq(10)
    expect(json[:allocated_quantity]).to eq(4)
    expect(json[:available_quantity]).to eq(6)
  end

  it "shelf_name falls back to empty string" do
    stock = stocks(:b_001)
    json = StockSerializer.new(stock).as_json
    expect(json[:shelf_name]).to eq("")
  end
end
