# frozen_string_literal: true

require "rails_helper"

# AIツールの整形（レポート行 → LLMへ渡すHash）を、レポートをスタブ入力に
# して検証する。集計そのものの検証は各レポートのspecが担う。
RSpec.describe "AiAssistant::Tools formatting with stubbed reports" do
  def product(code:, name:)
    instance_double(ProductVariant, sku: code, product_name: name)
  end

  it "stock_days_report formats stubbed rows" do
    rows = [
      Reports::StockDaysReport::Row.new(
        product_variant: product(code: "SD-T1", name: "商品T1"),
        allocatable_quantity: 12, stock_days: 3.04, warning_level: "critical"
      ),
      Reports::StockDaysReport::Row.new(
        product_variant: product(code: "SD-T2", name: "商品T2"),
        allocatable_quantity: 0, stock_days: nil, warning_level: "no_history"
      )
    ]
    report = instance_double(Reports::StockDaysReport, period_days: 30, rows: rows)

    result = AiAssistant::Tools::StockDaysReport.new({}, report: report).call

    expect(result[:period_days]).to eq(30)
    expect(result[:rows]).to eq([
      { code: "SD-T1", name: "商品T1", allocatable_quantity: 12,
        stock_days: 3.0, warning_label: "7日未満" },
      { code: "SD-T2", name: "商品T2", allocatable_quantity: 0,
        stock_days: nil, warning_label: "実績なし" }
    ])
  end

  it "abc_analysis formats counts, top products and suggestions from stubbed rows" do
    storage = Reports::AbcAnalysis::Storage.new(
      warehouse_code: "MAIN", warehouse_name: "メイン倉庫",
      location_code: "A", location_name: "奥", location_priority: 90,
      shelf_code: "A-1", quantity: 5
    )
    rows = [
      Reports::AbcAnalysis::Row.new(
        product_variant: product(code: "ABC-T1", name: "商品T1"),
        net_shipped_quantity: 70, cumulative_percent: 70.0,
        classification: "A", storages: [ storage ], suggestion: "near"
      ),
      Reports::AbcAnalysis::Row.new(
        product_variant: product(code: "ABC-T2", name: "商品T2"),
        net_shipped_quantity: 0, cumulative_percent: nil,
        classification: "C", storages: [], suggestion: nil
      )
    ]
    analysis = instance_double(Reports::AbcAnalysis, period_days: 90, rows: rows)

    result = AiAssistant::Tools::AbcAnalysis.new({}, analysis: analysis).call

    expect(result[:period_days]).to eq(90)
    expect(result[:classification_counts]).to eq("A" => 1, "C" => 1)
    expect(result[:top_products].first).to eq(
      code: "ABC-T1", name: "商品T1", classification: "A",
      net_shipped_quantity: 70, cumulative_percent: 70.0,
      suggestion: "出荷口に近いロケーションへの移動を検討"
    )
    expect(result[:relocation_suggestions].size).to eq(1)
    expect(result[:relocation_suggestions].first[:storages])
      .to eq([ "MAIN / A 奥（優先順位90）/ 棚A-1: 5個" ])
  end
end
