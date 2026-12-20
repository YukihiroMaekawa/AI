# frozen_string_literal: true

require "rails_helper"

# 商品CSVの行解析（行→属性ハッシュ）の単体検証。
# 取り込み全体の流れは spec/requests/products_csv_import_spec.rb が担保し、
# ここは委譲先の変換とエラー文言だけを固定する
RSpec.describe Products::ProductCsvRowParser do
  def build_parser(plans: {}, suppliers: {}, by_sales_code: {}, by_sku: {})
    described_class.new(
      plans_by_code: plans, suppliers_by_code: suppliers,
      variants_by_sales_code: by_sales_code, variants_by_sku: by_sku,
      sales_units_by_plan_code: {
        sales_units(:summer_festival_fc).product_plan_code => sales_units(:summer_festival_fc)
      }
    )
  end

  def variant_row(overrides = {})
    {
      "sales_code" => "0001-1", "sku" => "1111", "color" => "白", "size" => "100",
      "ticket_type" => "", "price" => "1500", "tax_rate" => "10", "category" => "衣類",
      "weight_grams" => "300", "packing_type" => "small", "packaging_size" => "100",
      "mail_delivery" => "false", "cool_delivery" => "false",
      "hazardous" => "1", "fragile" => "0", "volume_rate" => "20",
      "low_stock_threshold" => "5", "default_supplier_code" => "", "coupon" => "true",
      "artist_ticket" => "false"
    }.merge(overrides)
  end

  it "商品コードと商品名を先頭行から組み立て、未入力を弾く" do
    parser = build_parser
    header, error = parser.product_header("product_code" => " 0001 ", "product_name" => " 洋服 ")

    expect(header).to eq(code: "0001", name: "洋服", venue: nil)
    expect(error).to be_nil

    header, error = parser.product_header("product_code" => "", "product_name" => "洋服")
    expect(header).to be_nil
    expect(error).to eq("商品コードが未入力です")

    header, error = parser.product_header("product_code" => "0001", "product_name" => "")
    expect(header).to be_nil
    expect(error).to eq("商品名が未入力です")
  end

  it "特性・戸籍の属性ハッシュを組み立てる" do
    parsed, error = build_parser.variant_row(variant_row, "0001")

    expect(error).to be_nil
    expect(parsed[:existing]).to be_nil
    expect(parsed[:variant]).to eq(
      sales_code: "0001-1", sku: "1111", color: "白", size: "100", ticket_type: nil,
      price: 1500, tax_rate: 10
    )
    expect(parsed[:registry]).to include(
      category: "衣類", weight_grams: 300, packing_type: "small",
      mail_delivery: false, hazardous: true, fragile: false, coupon: true,
      packaging_size: 100, volume_rate: 20, low_stock_threshold: 5, default_supplier: nil,
      artist_ticket: false
    )
  end

  it "不正な整数・真偽値は理由を返す" do
    _parsed, error = build_parser.variant_row(variant_row("price" => "abc"), "0001")
    expect(error).to eq("販売金額が不正です: abc")

    _parsed, error = build_parser.variant_row(variant_row("coupon" => "yes"), "0001")
    expect(error).to eq("クーポン対象が不正です: yes")
  end

  it "梱包サイズ区分は80・100・200のいずれかに限る" do
    _parsed, error = build_parser.variant_row(variant_row("packaging_size" => "150"), "0001")
    expect(error).to eq("梱包サイズが不正です: 150")
  end

  it "ファイル内の販売用商品CD・SKU重複を弾く" do
    parser = build_parser
    parser.variant_row(variant_row, "0001")

    _parsed, error = parser.variant_row(variant_row("sku" => "2222"), "0001")
    expect(error).to eq("販売用商品CDがファイル内で重複しています: 0001-1")

    _parsed, error = parser.variant_row(variant_row("sales_code" => "0001-2"), "0001")
    expect(error).to eq("SKUがファイル内で重複しています: 1111")
  end

  it "別の商品の特性を指す行を弾く" do
    existing = instance_double(ProductVariant, id: 1,
                                               product: instance_double(Product, code: "9999"))
    parser = build_parser(by_sales_code: { "0001-1" => existing })

    _parsed, error = parser.variant_row(variant_row, "0001")

    expect(error).to eq("販売用商品CDまたはSKUが別の商品に登録されています: 0001-1 / 1111")
  end

  it "企画コード空欄で企画名だけある行を弾く" do
    row = { "product_plan_code" => "", "product_plan_name" => "2026春物",
            "sales_start_on" => "", "sales_end_on" => "" }

    _attributes, error = build_parser.plan_attributes(row)

    expect(error).to eq("商品企画コードが未入力です")
  end

  it "企画の販売期間を日付に解釈し、不正な日付は理由を返す" do
    row = { "product_plan_code" => "2026-SPRING", "product_plan_name" => "2026春物",
            "sales_start_on" => "2026-03-01", "sales_end_on" => "2026-05-31" }
    attributes, error = build_parser.plan_attributes(row)

    expect(error).to be_nil
    expect(attributes).to eq(code: "2026-SPRING", name: "2026春物", artist: nil, sales_unit: nil,
                             sales_type: "standard", ticket_issuance_method: nil,
                             sales_start_on: Date.new(2026, 3, 1),
                             sales_end_on: Date.new(2026, 5, 31))

    _attributes, error = build_parser.plan_attributes(row.merge("sales_start_on" => "2026/03/01"))
    expect(error).to eq("販売開始日が不正です: 2026/03/01")
  end

  it "チケット企画はアーティストを解決し、チケット種別と価格を保持する" do
    artist = artists(:tour_artist)
    sales_unit = sales_units(:summer_festival_fc)
    plan = ProductPlan.create!(name: "夏ツアー", artist: artist, sales_unit: sales_unit,
                               sales_type: "ticket", ticket_issuance_method: "qr")
    parser = described_class.new(
      plans_by_code: { plan.code => plan }, suppliers_by_code: {},
      variants_by_sales_code: {}, variants_by_sku: {},
      artists_by_code: { artist.code => artist }, venues_by_code: {},
      sales_units_by_plan_code: {
        sales_unit.product_plan_code => sales_unit
      }
    )
    attributes, error = parser.plan_attributes(
      "product_plan_code" => plan.code, "product_plan_name" => "夏ツアー",
      "sales_type" => "ticket", "ticket_issuance_method" => "qr",
      "artist_code" => artist.code, "sales_start_on" => "", "sales_end_on" => ""
    )
    parsed, variant_error = parser.variant_row(
      variant_row("product_plan_code" => plan.code, "sales_type" => "ticket",
                  "ticket_issuance_method" => "qr", "ticket_type" => "S席",
                  "artist_ticket" => "true"), "TOUR-PRODUCT"
    )

    expect(error).to be_nil
    expect(attributes).to include(sales_type: "ticket", ticket_issuance_method: "qr", artist: artist,
                                  sales_unit: sales_unit)
    expect(variant_error).to be_nil
    expect(parsed[:variant]).to include(ticket_type: "S席", price: 1500)
    expect(parsed[:registry]).to include(artist_ticket: true, category: nil, weight_grams: nil)
  end
end
