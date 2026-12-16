# frozen_string_literal: true

require "rails_helper"

# 業務リスト・マスター・レポートのページング（リファクタ候補1）。
# 1ページ20件で、総件数と総ページ数を props の pagination で返す。
# 一括操作の対象（選択したID）やCSV出力の全件取得はページングの影響を受けない。
RSpec.describe "Business list pagination" do
  def create_orders(count, status:)
    count.times.map do |i|
      create_order_with_line(
        order_number: format("ORD-PAGE-%03d", i + 1), product: products(:one), quantity: 1,
        delivery_date: Date.new(2027, 1, 1) + i, status: status
      )
    end
  end

  def expect_pagination(total_count:, page: 1)
    expect(inertia_props.fetch("pagination")).to eq(
      "page" => page,
      "total_pages" => (total_count / 20.0).ceil,
      "total_count" => total_count
    )
  end

  it "allocation list paginates pending and allocated orders in delivery order" do
    create_orders(25, status: "pending")
    total = Order.where(status: %w[pending allocated]).count

    get allocations_path
    expect(inertia_props.fetch("orders").size).to eq(20)
    expect_pagination(total_count: total)

    get allocations_path, params: { page: 2 }
    expect(inertia_props.fetch("orders").size).to eq(total - 20)
    expect_pagination(total_count: total, page: 2)
  end

  it "packing list paginates allocated and packed orders" do
    create_orders(25, status: "allocated")
    total = Order.where(status: %w[allocated packed partially_shipped]).count

    get packings_path
    expect(inertia_props.fetch("orders").size).to eq(20)
    expect_pagination(total_count: total)

    get packings_path, params: { page: 2 }
    expect(inertia_props.fetch("orders").size).to eq(total - 20)
  end

  it "shipments index paginates waiting boxes" do
    run = PackingRun.create!
    create_orders(25, status: "packed").each_with_index do |order, i|
      ShipmentBox.create!(order: order, packing_run: run, sequence: 1,
                          delivery_type: "normal", slip_number: format("DSP-PAGE-%03d", i + 1))
    end
    total = ShipmentBox.where(status: "packed").count

    get shipments_path
    expect(inertia_props.fetch("waiting").size).to eq(20)
    expect_pagination(total_count: total)

    get shipments_path, params: { page: 2 }
    expect(inertia_props.fetch("waiting").size).to eq(total - 20)
  end

  it "master lists paginate shelves, locations, warehouses and webhooks" do
    location = locations(:a001)
    25.times { |i| Shelf.create!(location: location, code: format("P%03d", i + 1), name: "棚") }
    get shelves_path
    expect(inertia_props.fetch("shelves").size).to eq(20)
    expect_pagination(total_count: Shelf.count)

    25.times do |i|
      Location.create!(warehouse: warehouses(:main), code: format("LP%03d", i + 1), name: "ロケ")
    end
    get locations_path
    expect(inertia_props.fetch("locations").size).to eq(20)
    expect_pagination(total_count: Location.count)
    # 件数集計（棚の数）もページング後も正しい
    expect(inertia_props.fetch("locations").first).to have_key("shelves_count")

    25.times { |i| Warehouse.create!(code: format("WP%03d", i + 1), name: "倉庫") }
    get warehouses_path
    expect(inertia_props.fetch("warehouses").size).to eq(20)
    expect_pagination(total_count: Warehouse.count)

    25.times do |i|
      Webhook.create!(name: "hook#{i + 1}", url: "https://example.com/#{i + 1}",
                      secret: "secret", events: [])
    end
    get webhooks_path
    expect(inertia_props.fetch("webhooks").size).to eq(20)
    expect_pagination(total_count: Webhook.count)
  end

  it "report screens paginate rows for display" do
    25.times { |i| create_product(code: format("SKU-PAGE-%03d", i + 1)) }

    get abc_report_path
    expect(inertia_props.fetch("rows").size).to eq(20)
    expect_pagination(total_count: Product.count)

    get stock_days_report_path
    expect(inertia_props.fetch("rows").size).to eq(20)
    expect_pagination(total_count: Product.count)

    # 滞留在庫は在庫があり最終出荷（無ければ登録）から30日以上のSKUだけが対象
    Product.where("code LIKE 'SKU-PAGE-%'").find_each do |product|
      product.product_variants.first.update_columns(created_at: 100.days.ago)
      Stock.create!(product_variant: product.product_variants.first, shelf: shelves(:a001_001), quantity: 1)
    end
    get stagnant_stock_report_path
    expect(inertia_props.fetch("rows").size).to eq(20)
    expect(inertia_props.fetch("pagination").fetch("total_count")).to be >= 25

    get abc_report_path, params: { page: 2 }
    expect(inertia_props.fetch("rows").size).to eq(Product.count - 20)
  end

  it "sales report paginates rows but keeps the overall total" do
    get sales_report_path
    expect(inertia_props.fetch("pagination")).to include("page" => 1)
    expect(inertia_props.fetch("total")).to have_key("amount_including_tax")
  end
end
