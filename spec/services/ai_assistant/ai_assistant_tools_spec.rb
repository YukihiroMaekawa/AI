# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Tools do
  it "defines every executable tool exactly once" do
    names = described_class.definitions(ai_admin).map { |definition| definition[:name] }
    expect(names.uniq).to eq(names)
    names.each do |name|
      expect(described_class.execute(name, {}, user: ai_admin)).to be_a(Hash)
    end
  end

  it "returns an error for an unknown tool instead of raising" do
    expect(described_class.execute("delete_everything", {}, user: ai_admin))
      .to eq(error: "未知のツールです: delete_everything")
  end

  it "returns an error for an invalid status instead of ignoring it" do
    %w[search_orders inbound_schedules purchase_orders batch_runs inquiries
       webhook_deliveries].each do |tool|
      result = described_class.execute(tool, { "status" => "bogus" }, user: ai_admin)
      expect(result[:error]).to include("不正なステータスです: bogus"), tool
    end
    expect(described_class.execute("search_orders", { "status" => "bogus" }, user: ai_admin)[:error])
      .to include("pending")
  end

  it "search_stock returns quantities including allocatable" do
    create_stocked_product(code: "AI-001", quantity: 10, allocated_quantity: 3)

    result = described_class.execute("search_stock", { "keyword" => "AI-001" }, user: ai_admin)

    row = result[:products].find { |product| product[:sku] == "AI-001" }
    expect(row).to include(quantity: 10, allocated_quantity: 3, allocatable_quantity: 7)
  end

  it "search_stock treats LIKE wildcards in the keyword as literals" do
    create_stocked_product(code: "AI-002", quantity: 1)

    result = described_class.execute("search_stock", { "keyword" => "%" }, user: ai_admin)

    expect(result[:products].map { |product| product[:sku] }).not_to include("AI-002")
  end

  it "order_detail returns lines and an error for a missing order" do
    product = create_stocked_product(code: "AI-003", quantity: 5)[:product]
    create_order_with_line(order_number: "ORD-AI-1", product: product, quantity: 2)

    result = described_class.execute("order_detail", { "order_number" => "ORD-AI-1" }, user: ai_admin)
    expect(result[:status_label]).to eq("未出荷")
    expect(result[:lines]).to eq([ { sales_code: "AI-003", product_name: "商品AI-003", quantity: 2,
                                     unit_price: nil, tax_rate: nil, amount: nil, coupon_code: nil,
                                     coupon_discount_amount: 0 } ])
    expect(result[:total_amount]).to be_nil

    expect(described_class.execute("order_detail", { "order_number" => "NOPE" }, user: ai_admin)[:error])
      .to include("見つかりません")
  end

  it "overdue_orders and low_stock_alerts reuse the existing judgments" do
    product = create_stocked_product(code: "AI-004", quantity: 1, low_stock_threshold: 5)[:product]
    create_order_with_line(order_number: "ORD-AI-2", product: product, quantity: 1,
                           delivery_date: Date.current - 3)

    overdue = described_class.execute("overdue_orders", {}, user: ai_admin)
    expect(overdue[:orders].map { |order| order[:order_number] }).to include("ORD-AI-2")

    alerts = described_class.execute("low_stock_alerts", {}, user: ai_admin)
    expect(alerts[:alerts].map { |alert| alert[:code] }).to include("AI-004")
  end

  it "expiring_stock includes expired lots within the window" do
    data = create_stocked_product(code: "AI-005", quantity: 4)
    data[:stock].update!(expiry_date: Date.current - 1)

    result = described_class.execute("expiring_stock", { "within_days" => 7 }, user: ai_admin)

    lot = result[:lots].find { |entry| entry[:sku] == "AI-005" }
    expect(lot).to include(expired: true, quantity: 4)
  end

  it "shortage_summary reports when no simulation has run" do
    ShortageSimulationRun.delete_all

    expect(described_class.execute("shortage_summary", {}, user: ai_admin)[:error])
      .to include("まだ実行されていません")
  end

  # 商品を指定数量だけ出庫済みにして箱を返す
  def ship_product(data, code, quantity, shipped_at: 1.day.ago)
    order = create_packed_order(order_number: "ORD-#{code}-#{SecureRandom.hex(2)}",
                                product: data[:product], quantity: quantity,
                                warehouse: data[:warehouse], inspect: true)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    box.update!(shipped_at: shipped_at)
    box
  end

  it "stagnant_stock lists products not shipped for the threshold days" do
    data = create_stocked_product(code: "AI-006", quantity: 8)
    data[:product].update!(created_at: 100.days.ago)

    result = described_class.execute("stagnant_stock", { "threshold_days" => 90 }, user: ai_admin)

    expect(result[:threshold_days]).to eq(90)
    row = result[:products].find { |product| product[:code] == "AI-006" }
    expect(row).to include(total_quantity: 8, last_shipped_on: nil)
    expect(row[:stagnant_days]).to be >= 100

    # 選択肢以外のしきい値は既定の30日に正規化される
    expect(described_class.execute("stagnant_stock", { "threshold_days" => 45 }, user: ai_admin)[:threshold_days])
      .to eq(30)
  end

  it "abc_analysis returns classification counts and top products" do
    data = create_stocked_product(code: "AI-007", quantity: 100)
    ship_product(data, "AI-007", 10)

    result = described_class.execute("abc_analysis", { "period_days" => 90 }, user: ai_admin)

    expect(result[:period_days]).to eq(90)
    expect(result[:classification_counts].values.sum).to eq(Product.count)
    top = result[:top_products].find { |product| product[:code] == "AI-007" }
    expect(top).to include(classification: "A", net_shipped_quantity: 10)
    expect(result[:relocation_suggestions]).to be_an(Array)
  end

  it "recent_returns summarizes returns by reason with restock status" do
    data = create_stocked_product(code: "AI-008", quantity: 10)
    box = ship_product(data, "AI-008", 2)
    ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))

    result = described_class.execute("recent_returns", {}, user: ai_admin)

    expect(result[:counts_by_reason]["不良品"]).to be >= 1
    entry = result[:returns].find { |item| item[:slip_number] == box.slip_number }
    expect(entry).to include(reason_label: "不良品", restocked: false)
    expect(entry[:order_numbers]).to be_present
  end

  it "batch_runs reports running and failed counts and filters by status" do
    BatchRun.create!(kind: "bulk_allocation", status: "failed",
                     error_message: "テスト失敗", finished_at: Time.current)

    result = described_class.execute("batch_runs", { "status" => "failed" }, user: ai_admin)

    expect(result[:failed_count]).to be >= 1
    expect(result[:batch_runs].map { |run| run[:status_label] }.uniq).to eq([ "失敗" ])
    expect(result[:batch_runs].first).to include(kind_label: "一括引当")
  end

  it "stock_disposals summarizes disposed quantities by reason" do
    data = create_stocked_product(code: "AI-009", quantity: 10)
    StockDisposal.create!(stock: data[:stock], disposal_reason: disposal_reasons(:damaged),
                          quantity: 3)

    result = described_class.execute("stock_disposals", {}, user: ai_admin)

    expect(result[:quantities_by_reason]["破損"]).to be >= 3
    entry = result[:disposals].find { |item| item[:sku] == "AI-009" }
    expect(entry).to include(quantity: 3, reason_label: "破損")
  end

  it "inquiries summarizes counts by status and category with recent inquiries" do
    product = create_stocked_product(code: "AI-010", quantity: 5)[:product]
    order = create_order_with_line(order_number: "ORD-AI-10", product: product, quantity: 1)
    inquiry = Inquiry.create!(subject: "配送が遅い", customer_name: "佐藤花子",
                              customer_contact: "090-0000-0000", category: "delivery",
                              order: order)
    inquiry.inquiry_messages.create!(sender_type: "customer", body: "まだ届きません")

    result = described_class.execute("inquiries", { "status" => "unhandled" }, user: ai_admin)

    expect(result[:unhandled_count]).to be >= 1
    expect(result[:counts_by_status]["未対応"]).to be >= 1
    expect(result[:counts_by_category]["配送について"]).to be >= 1
    expect(result[:counts_by_status].keys).to eq(%w[未対応 対応中 完了])
    entry = result[:inquiries].find { |item| item[:id] == inquiry.id }
    expect(entry).to include(subject: "配送が遅い", category_label: "配送について",
                             status_label: "未対応", related_order_number: "ORD-AI-10",
                             message_count: 1)
    expect(entry).not_to have_key(:customer_contact)

    expect(described_class.execute("inquiries", { "category" => "bogus" }, user: ai_admin)[:error])
      .to include("不正な分類です: bogus")
  end

  it "recent_shipments lists shipped boxes newest first" do
    data = create_stocked_product(code: "AI-011", quantity: 10)
    box = ship_product(data, "AI-011", 2, shipped_at: Time.current)

    result = described_class.execute("recent_shipments", {}, user: ai_admin)

    expect(result[:shipped_today_count]).to be >= 1
    entry = result[:shipments].find { |item| item[:slip_number] == box.slip_number }
    expect(entry).to include(status_label: "出庫済", delivery_type_label: "通常")
    expect(entry[:order_numbers]).to be_present
    expect(entry[:carrier_label]).to be_present
  end

  it "webhook_deliveries reports pending and failed counts and filters by status" do
    webhook = Webhook.create!(name: "AIテスト送信先", url: "https://example.com/hook",
                              secret: "test-secret", events: [ "order.created" ])
    WebhookDelivery.create!(webhook: webhook, event: "order.created", status: "failed",
                            attempts_count: 4, last_response_code: 500,
                            last_error: "接続失敗")

    result = described_class.execute("webhook_deliveries", { "status" => "failed" }, user: ai_admin)

    expect(result[:failed_count]).to be >= 1
    entry = result[:deliveries].find { |item| item[:webhook_name] == "AIテスト送信先" }
    expect(entry).to include(status_label: "失敗", attempts_count: 4,
                             last_response_code: 500)
    expect(entry).not_to have_key(:url)
  end
  it "customers summarizes balances and recent point transactions without contact fields" do
    result = described_class.execute("customers", { "keyword" => "CUS-001" }, user: ai_admin)

    expect(result[:customer_count]).to eq(Customer.count)
    expect(result[:total_point_balance]).to eq(Customer.sum(:point_balance))
    entry = result[:customers].sole
    expect(entry).to include(code: "CUS-001", name: "顧客A", point_balance: 91,
                             rank: 1, point_rate_percent: 1,
                             cumulative_purchase_amount: 0, orders_count: 2)
    expect(entry).not_to have_key(:email)
    expect(entry).not_to have_key(:phone)
    expect(entry).not_to have_key(:address)
    tx = result[:recent_point_transactions].find { |row| row[:order_number] == "ORD-2026-002" }
    expect(tx).to include(customer_code: "CUS-001", kind_label: "付与", points: 1,
                          balance_after: 91)
  end

  it "sales_summary aggregates recorded sales by product with returns deducted" do
    SalesRecord.create!(
      sale_date: Time.zone.today, kind: "sale", customer: customers(:cus_one),
      order_number: "ORD-AI-SALES", product_code: "SKU-001", product_name: "商品A", sales_code: "SKU-001", sku: "SKU-001",
      quantity: 2, unit_price: 1000, tax_rate: 10,
      amount_excluding_tax: 2000, tax_amount: 200, amount_including_tax: 2200
    )
    SalesRecord.create!(
      sale_date: Time.zone.today, kind: "return", customer: customers(:cus_one),
      order_number: "ORD-AI-SALES", product_code: "SKU-001", product_name: "商品A", sales_code: "SKU-001", sku: "SKU-001",
      quantity: -1, unit_price: 1000, tax_rate: 10,
      amount_excluding_tax: -1000, tax_amount: -100, amount_including_tax: -1100
    )

    result = described_class.execute("sales_summary", {}, user: ai_admin)

    expect(result[:group_by]).to eq("product")
    expect(result[:total]).to include(quantity: 1, amount_including_tax: 1100,
                                      sale_amount_including_tax: 2200,
                                      return_amount_including_tax: -1100)
    expect(result[:rows].sole).to include(label: "商品A", sub_label: "SKU-001",
                                          amount_including_tax: 1100)
  end

  it "sales_summary rejects invalid grouping and granularity" do
    expect(described_class.execute("sales_summary", { "group_by" => "bogus" }, user: ai_admin)[:error])
      .to include("不正な集計軸です: bogus")
    expect(described_class.execute("sales_summary", { "granularity" => "year" }, user: ai_admin)[:error])
      .to include("不正な粒度です: year")
  end
end
