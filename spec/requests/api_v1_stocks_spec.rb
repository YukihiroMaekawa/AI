# frozen_string_literal: true

require "rails_helper"

# 外部連携用の在庫照会API（/api/v1/stocks）のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-stocks.md を参照。
RSpec.describe "Api::V1 stocks" do
  include ApiKeyAuth

  # SKU-001 は MAIN 倉庫に 10 + 20 = 30（fixtures）。
  # SUB 倉庫にも在庫を置いて倉庫別内訳を確認できるようにする
  def create_sub_stock(quantity:, allocated_quantity: 0, expired_quantity: 0, expiry_date: nil)
    location = Location.create!(warehouse: warehouses(:sub), code: "S001", name: "サブ棚場")
    shelf = Shelf.create!(location: location, code: "001")
    Stock.create!(
      product_variant: product_variants(:one), shelf: shelf, quantity: quantity,
      allocated_quantity: allocated_quantity, expired_quantity: expired_quantity,
      expiry_date: expiry_date
    )
  end

  it "requires an API key" do
    get api_v1_stock_path("SKU-001")
    expect(response).to have_http_status(:unauthorized)
    expect(response_json["errors"]).to eq([ "認証に失敗しました" ])
  end

  it "show returns totals and warehouse breakdown by sku" do
    create_sub_stock(quantity: 7, allocated_quantity: 2)

    get api_v1_stock_path("SKU-001"), headers: auth_headers

    expect(response).to have_http_status(:success)
    expect(response_json["product_code"]).to eq("SKU-001")
    expect(response_json["product_name"]).to eq("商品A")
    expect(response_json["quantity"]).to eq(37)
    expect(response_json["allocated_quantity"]).to eq(2)
    expect(response_json["expired_quantity"]).to eq(0)
    expect(response_json["allocatable_quantity"]).to eq(35)
    expect(response_json["warehouses"]).to eq([
      { "warehouse_code" => "MAIN", "warehouse_name" => "メイン倉庫",
        "quantity" => 30, "allocated_quantity" => 0,
        "expired_quantity" => 0, "allocatable_quantity" => 30 },
      { "warehouse_code" => "SUB", "warehouse_name" => "サブ倉庫",
        "quantity" => 7, "allocated_quantity" => 2,
        "expired_quantity" => 0, "allocatable_quantity" => 5 }
    ])
  end

  it "show subtracts allocated and expired quantities, floored at zero per lot" do
    # 在庫10・引当8・期限切れ5 のロットは引当可能数が負になるため0に丸める
    create_sub_stock(quantity: 10, allocated_quantity: 8, expired_quantity: 5,
                     expiry_date: Date.current - 1)

    get api_v1_stock_path("SKU-001"), headers: auth_headers

    expect(response_json["quantity"]).to eq(40)
    expect(response_json["allocated_quantity"]).to eq(8)
    expect(response_json["expired_quantity"]).to eq(5)
    # MAIN の30に SUB の0を加えた値（全体で引くと27になってしまう）
    expect(response_json["allocatable_quantity"]).to eq(30)
    sub = response_json["warehouses"].find { |w| w["warehouse_code"] == "SUB" }
    expect(sub["allocatable_quantity"]).to eq(0)
  end

  it "show with warehouse_code limits totals to that warehouse" do
    create_sub_stock(quantity: 7, allocated_quantity: 2)

    get api_v1_stock_path("SKU-001"), params: { warehouse_code: "SUB" },
        headers: auth_headers

    expect(response_json["quantity"]).to eq(7)
    expect(response_json["allocatable_quantity"]).to eq(5)
    expect(response_json["warehouses"].map { |w| w["warehouse_code"] }).to eq([ "SUB" ])
  end

  it "show returns zeros for a sku without stock" do
    create_product(code: "SKU-999", name: "在庫なし商品", category: "食品",
                    weight_grams: 100, packing_type: "small")

    get api_v1_stock_path("SKU-999"), headers: auth_headers

    expect(response).to have_http_status(:success)
    expect(response_json["quantity"]).to eq(0)
    expect(response_json["allocatable_quantity"]).to eq(0)
    expect(response_json["warehouses"]).to eq([])
  end

  it "show returns 404 for an unknown sku" do
    get api_v1_stock_path("NO-SUCH-CODE"), headers: auth_headers

    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "SKU NO-SUCH-CODE の商品特性が見つかりません" ])
  end

  it "does not expose artist ticket variants through inventory inquiries" do
    ticket = create_ticket_product(code: "API-TICKET")

    get api_v1_stock_path(ticket.sku), headers: auth_headers
    expect(response).to have_http_status(:not_found)

    get api_v1_stocks_path, headers: auth_headers
    expect(response_json.fetch("stocks").map { |stock| stock.fetch("sku") })
      .not_to include(ticket.sku)
  end

  it "show returns 404 for an unknown warehouse code" do
    get api_v1_stock_path("SKU-001"), params: { warehouse_code: "NOPE" },
        headers: auth_headers

    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "倉庫コード NOPE の倉庫が見つかりません" ])
  end

  it "index lists all skus in sku order with pagination" do
    get api_v1_stocks_path, headers: auth_headers

    expect(response).to have_http_status(:success)
    expect(response_json["stocks"].map { |s| s["sku"] }).to eq(%w[SKU-001 SKU-002])
    expect(response_json["stocks"].first["allocatable_quantity"]).to eq(30)
    expect(response_json["stocks"].last["allocatable_quantity"]).to eq(5)
    expect(response_json["pagination"]).to eq(
      { "page" => 1, "total_pages" => 1, "total_count" => 2 }
    )
  end

  it "index with warehouse_code limits totals to that warehouse" do
    create_sub_stock(quantity: 7)

    get api_v1_stocks_path, params: { warehouse_code: "SUB" }, headers: auth_headers

    sku001 = response_json["stocks"].find { |s| s["sku"] == "SKU-001" }
    sku002 = response_json["stocks"].find { |s| s["sku"] == "SKU-002" }
    expect(sku001["quantity"]).to eq(7)
    expect(sku002["quantity"]).to eq(0)
    expect(sku002["warehouses"]).to eq([])
  end

  it "records an audit log row for the inquiry" do
    expect {
      get api_v1_stock_path("SKU-001"), headers: auth_headers
    }.to change { AuditLog.count }.by(1)

    log = AuditLog.last
    expect(log.channel).to eq("api")
    expect(log.feature).to eq("stocks")
    expect(log.action).to eq("show")
    expect(log.result).to eq("success")
  end
end
