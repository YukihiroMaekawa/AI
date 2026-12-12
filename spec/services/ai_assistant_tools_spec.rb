# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistantTools do
  it "defines every executable tool exactly once" do
    names = described_class.definitions.map { |definition| definition[:name] }
    expect(names.uniq).to eq(names)
    names.each do |name|
      expect(described_class.execute(name, {})).to be_a(Hash)
    end
  end

  it "returns an error for an unknown tool instead of raising" do
    expect(described_class.execute("delete_everything", {}))
      .to eq(error: "未知のツールです: delete_everything")
  end

  it "search_stock returns quantities including allocatable" do
    create_stocked_product(code: "AI-001", quantity: 10, allocated_quantity: 3)

    result = described_class.execute("search_stock", { "keyword" => "AI-001" })

    row = result[:products].find { |product| product[:code] == "AI-001" }
    expect(row).to include(quantity: 10, allocated_quantity: 3, allocatable_quantity: 7)
  end

  it "search_stock treats LIKE wildcards in the keyword as literals" do
    create_stocked_product(code: "AI-002", quantity: 1)

    result = described_class.execute("search_stock", { "keyword" => "%" })

    expect(result[:products].map { |product| product[:code] }).not_to include("AI-002")
  end

  it "order_detail returns lines and an error for a missing order" do
    product = create_stocked_product(code: "AI-003", quantity: 5)[:product]
    create_order_with_line(order_number: "ORD-AI-1", product: product, quantity: 2)

    result = described_class.execute("order_detail", { "order_number" => "ORD-AI-1" })
    expect(result[:status_label]).to eq("未出荷")
    expect(result[:lines]).to eq([ { product_code: "AI-003", product_name: "商品AI-003", quantity: 2 } ])

    expect(described_class.execute("order_detail", { "order_number" => "NOPE" })[:error])
      .to include("見つかりません")
  end

  it "overdue_orders and low_stock_alerts reuse the existing judgments" do
    product = create_stocked_product(code: "AI-004", quantity: 1, low_stock_threshold: 5)[:product]
    create_order_with_line(order_number: "ORD-AI-2", product: product, quantity: 1,
                           delivery_date: Date.current - 3)

    overdue = described_class.execute("overdue_orders", {})
    expect(overdue[:orders].map { |order| order[:order_number] }).to include("ORD-AI-2")

    alerts = described_class.execute("low_stock_alerts", {})
    expect(alerts[:alerts].map { |alert| alert[:code] }).to include("AI-004")
  end

  it "expiring_stock includes expired lots within the window" do
    data = create_stocked_product(code: "AI-005", quantity: 4)
    data[:stock].update!(expiry_date: Date.current - 1)

    result = described_class.execute("expiring_stock", { "within_days" => 7 })

    lot = result[:lots].find { |entry| entry[:product_code] == "AI-005" }
    expect(lot).to include(expired: true, quantity: 4)
  end

  it "shortage_summary reports when no simulation has run" do
    ShortageSimulationRun.delete_all

    expect(described_class.execute("shortage_summary", {})[:error])
      .to include("まだ実行されていません")
  end
end
