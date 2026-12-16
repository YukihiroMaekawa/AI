# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stocks" do
  it "index groups stocks by sku with totals per location and shelf" do
    get stocks_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("商品A")
    expect(response.body).to include('"total_quantity":30')
    expect(response.body).to include('"shelf_code":"001"')
  end

  it "index marks groups whose sku is below its low stock threshold" do
    # フィクスチャ: 商品A は未引当30。下限31でアラート、下限30ではアラートにしない
    product_registries(:one).update!(low_stock_threshold: 31)
    get stocks_path
    groups = inertia_props.fetch("groups")
    group_a = groups.find { |group| group.dig("product_variant", "sku") == "SKU-001" }
    expect(group_a.fetch("low_stock_alert")).to eq(
      "unallocated_quantity" => 30, "low_stock_threshold" => 31
    )
    # 下限未設定の商品B のグループは null
    group_b = groups.find { |group| group.dig("product_variant", "sku") == "SKU-002" }
    expect(group_b.fetch("low_stock_alert")).to be_nil

    product_registries(:one).update!(low_stock_threshold: 30)
    get stocks_path
    group_a = inertia_props.fetch("groups").find { |group| group.dig("product_variant", "sku") == "SKU-001" }
    expect(group_a.fetch("low_stock_alert")).to be_nil
  end

  it "same sku can be stocked on multiple shelves" do
    product = products(:one)
    expect(product.stocks.count).to eq(2)
    expect(product.stocks.sum(&:quantity)).to eq(30)
  end

  it "duplicate sku, shelf and expiry merges into the existing lot" do
    expect {
      post stocks_path, params: { stock: {
        product_variant_id: product_variants(:one).id, shelf_id: shelves(:a001_001).id, quantity: 3
      } }
    }.not_to change { Stock.count }
    expect(stocks(:a_001).reload.quantity).to eq(13)
  end

  it "create stock on a new shelf and update quantity" do
    expect {
      post stocks_path, params: { stock: {
        product_variant_id: product_variants(:two).id, shelf_id: shelves(:a001_001).id, quantity: 7
      } }
    }.to change { Stock.count }.by(1)
    stock = Stock.find_by(product_variant: product_variants(:two), shelf: shelves(:a001_001))
    patch stock_path(stock), params: { stock: { quantity: 9 } }
    expect(stock.reload.quantity).to eq(9)
  end

  it "negative quantity is rejected and destroy removes the stock" do
    stock = stocks(:a_001)
    patch stock_path(stock), params: { stock: { quantity: -1 } }
    expect(stock.reload.quantity).to eq(10)
    expect {
      delete stock_path(stock)
    }.to change { Stock.count }.by(-1)
  end

  it "product with stocks and shelf with stocks cannot be destroyed" do
    expect {
      delete product_path(products(:one))
    }.not_to change { Product.count }
    expect {
      delete shelf_path(shelves(:a001_001))
    }.not_to change { Shelf.count }
  end

  it "index paginates by warehouse and sku group without splitting groups" do
    warehouse = Warehouse.create!(code: "PGWH", name: "ページング倉庫")
    location = Location.create!(warehouse: warehouse, code: "PGL", name: "ページングロケ")
    shelf = Shelf.create!(location: location, code: "001", name: "棚1")
    codes = (1..21).map { |i| format("PG-%02d", i) }
    codes.each { |code| create_stocked_product(code: code, quantity: 5, shelf: shelf) }

    get stocks_path
    total_groups = response.body[/"total_count":(\d+)/, 1].to_i
    expect(total_groups).to be >= 21

    seen = []
    page_sizes = []
    (1..(total_groups / 20.0).ceil).each do |page|
      get stocks_path, params: { page: page }
      expect(response).to have_http_status(:success)
      page_sizes << response.body.scan(/"product_variant":\{"id":/).size
      seen.concat(response.body.scan(/"product_variant":\{"id":\d+,"sku":"([^"]+)"/).flatten)
    end
    expect(page_sizes.first).to eq(20)
    expect((seen & codes).sort).to eq(codes.sort)
    expect(seen.count { |code| codes.include?(code) }).to eq(codes.size)
  end

  it "index can be filtered by location" do
    get stocks_path, params: { location_id: locations(:a002).id }
    expect(response).to have_http_status(:success)
    expect(response.body).to include("商品B")
    expect(response.body).not_to include("商品A")
  end

  it "registering and editing stock reflects the expired quantity immediately" do
    travel_to Date.new(2026, 12, 10) do
      post stocks_path, params: { stock: {
        product_variant_id: product_variants(:one).id, shelf_id: shelves(:a001_001).id,
        quantity: 4, expiry_date: "2026-12-09"
      } }
      stock = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001),
                             expiry_date: Date.new(2026, 12, 9))
      expect(stock.quantity).to eq(4)
      expect(stock.expired_quantity).to eq(4)

      # 同じロットへの合算でも期限切れ数が追随する
      post stocks_path, params: { stock: {
        product_variant_id: product_variants(:one).id, shelf_id: shelves(:a001_001).id,
        quantity: 6, expiry_date: "2026-12-09"
      } }
      expect(stock.reload.quantity).to eq(10)
      expect(stock.expired_quantity).to eq(10)

      # 編集で数量を変えても、期限を未来へ延ばしても追随する
      patch stock_path(stock), params: { stock: { quantity: 8, expiry_date: "2026-12-09" } }
      expect(stock.reload.expired_quantity).to eq(8)

      patch stock_path(stock), params: { stock: { quantity: 8, expiry_date: "2027-03-31" } }
      expect(stock.reload.expired_quantity).to eq(0)
    end
  end
end
