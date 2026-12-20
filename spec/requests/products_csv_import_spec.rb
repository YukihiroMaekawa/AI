# frozen_string_literal: true

require "rails_helper"
require "csv"

RSpec.describe "Products CSV import/export" do
  # 1行分の既定値。テストごとに必要な列だけ上書きする
  def csv_row(overrides = {})
    defaults = {
      product_code: "0001", product_name: "洋服",
      product_plan_code: "", product_plan_name: "",
      artist_code: "", sales_type: "standard", ticket_issuance_method: "",
      sales_start_on: "", sales_end_on: "",
      venue_code: "", sales_code: "0001-1", sku: "1111", color: "白", size: "100",
      ticket_type: "",
      price: 1500, tax_rate: 10, category: "衣類", weight_grams: 300,
      packing_type: "small", packaging_size: 100,
      mail_delivery: "false", cool_delivery: "false",
      hazardous: "false", fragile: "false", volume_rate: 20,
      low_stock_threshold: 5, default_supplier_code: "", coupon: "false",
      subscription_delivery: "false", artist_ticket: "false"
    }
    values = defaults.merge(overrides)
    Products::ProductCsvImporter::HEADERS.map { |header| values[header.to_sym] }.join(",")
  end

  def product_csv(*rows)
    ([ Products::ProductCsvImporter::HEADERS.join(",") ] + rows).join("\n") + "\n"
  end

  def import(content)
    Products::ProductCsvImporter.call(content)
  end

  it "import page renders the products/import component" do
    get import_products_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"products/import"')
  end

  it "template download returns csv with headers and example rows" do
    get template_products_path
    expect(response).to have_http_status(:success)
    expect(response.body.lines.first.strip)
      .to eq(Products::ProductCsvImporter::HEADERS.join(","))
    expect(response.body).to include("0001-1,1111")
  end

  it "creates a product with plan, variants and registries from grouped rows" do
    content = product_csv(
      csv_row(product_plan_code: "2026-SPRING", product_plan_name: "2026春物",
              sales_start_on: "2026-03-01", sales_end_on: "2026-05-31",
              default_supplier_code: "SUP-001"),
      csv_row(product_plan_code: "2026-SPRING", product_plan_name: "2026春物",
              sales_start_on: "2026-03-01", sales_end_on: "2026-05-31",
              sales_code: "0001-2", sku: "2222", size: "110", price: 1600)
    )

    result = nil
    expect { result = import(content) }.to change { Product.count }.by(1)
    expect(result.imported).to eq(1)
    expect(result.skipped).to eq(0)

    product = Product.find_by!(code: "0001")
    expect(product.name).to eq("洋服")
    expect(product.product_plan.code).to eq("2026-SPRING")
    expect(product.product_plan.sales_start_on).to eq(Date.new(2026, 3, 1))
    expect(product.product_variants.count).to eq(2)

    variant = product.product_variants.find_by!(sales_code: "0001-1")
    expect(variant.sku).to eq("1111")
    expect(variant.price).to eq(1500)
    expect(variant.product_registry.category).to eq("衣類")
    expect(variant.product_registry.volume_rate).to eq(20)
    expect(variant.product_registry.packaging_size).to eq(100)
    expect(variant.product_registry.default_supplier).to eq(suppliers(:sup_one))
  end

  it "imports ticket plan, artist, venue and ticket variant without physical inventory fields" do
    result = import(product_csv(csv_row(
      product_code: "TICKET-CSV", product_name: "東京公演 8月1日",
      product_plan_code: "TOUR-2026-SUMMER-FC", product_plan_name: "2026年 夏ツアー",
      artist_code: "ART-001", sales_type: "ticket", ticket_issuance_method: "qr",
      venue_code: "VEN-001", ticket_type: "S席", price: 12_000,
      category: "", weight_grams: "", packing_type: "", packaging_size: "",
      volume_rate: "", low_stock_threshold: "", artist_ticket: "true"
    )))

    expect(result.imported).to eq(1)
    expect(result.skipped).to eq(0)
    product = Product.find_by!(code: "TICKET-CSV")
    variant = product.product_variants.first
    expect(product.product_plan).to have_attributes(sales_type: "ticket",
                                                     ticket_issuance_method: "qr")
    expect(product.product_plan.sales_unit).to eq(sales_units(:summer_festival_fc))
    expect(product.product_plan.artist).to eq(artists(:tour_artist))
    expect(product.venue).to eq(venues(:tokyo_dome))
    expect(variant).to have_attributes(ticket_type: "S席", price: 12_000)
    expect(variant.product_registry).to have_attributes(artist_ticket: true, category: nil)
  end

  it "updates an existing product and variant, adds new variants, keeps unlisted ones" do
    existing = create_product_with_distinct_codes(code: "0001", sales_code: "0001-1",
                                                  sku: "1111", price: 1000)
    other = existing.product.product_variants.build(sales_code: "0001-9", sku: "9999")
    other.build_product_registry(category: "衣類", weight_grams: 100, packing_type: "small")
    other.save!

    content = product_csv(
      csv_row(product_name: "洋服改", price: 1800, category: "アパレル"),
      csv_row(product_name: "洋服改", sales_code: "0001-2", sku: "2222", size: "110")
    )
    result = import(content)

    expect(result.imported).to eq(1)
    expect(result.skipped).to eq(0)
    product = Product.find_by!(code: "0001")
    expect(product.name).to eq("洋服改")
    expect(product.product_variants.count).to eq(3)
    expect(existing.reload.price).to eq(1800)
    expect(existing.product_registry.category).to eq("アパレル")
    expect(product.product_variants.find_by(sales_code: "0001-9")).to be_present
  end

  it "matches a variant by sku alone and updates its sales_code" do
    existing = create_product_with_distinct_codes(code: "0001", sales_code: "0001-1", sku: "1111")

    result = import(product_csv(csv_row(sales_code: "0001-1-NEW")))

    expect(result.imported).to eq(1)
    expect(existing.reload.sales_code).to eq("0001-1-NEW")
    expect(Product.find_by!(code: "0001").product_variants.count).to eq(1)
  end

  it "matches a variant by sales_code alone and updates its sku" do
    existing = create_product_with_distinct_codes(code: "0001", sales_code: "0001-1", sku: "1111")

    result = import(product_csv(csv_row(sku: "1111-NEW")))

    expect(result.imported).to eq(1)
    expect(existing.reload.sku).to eq("1111-NEW")
  end

  it "keeps an existing plan name when the plan name column is blank" do
    plan = ProductPlan.create!(code: "PLAN-1", name: "既存企画",
                               sales_start_on: Date.new(2026, 3, 1))
    create_product_with_distinct_codes(code: "0001", sales_code: "0001-1", sku: "1111",
                                       product_plan: plan)

    result = import(product_csv(csv_row(product_plan_code: "PLAN-1")))

    expect(result.imported).to eq(1)
    expect(plan.reload.name).to eq("既存企画")
    expect(plan.sales_start_on).to be_nil
  end

  it "skips rows whose sales_code or sku belongs to another product" do
    create_product_with_distinct_codes(code: "0001", sales_code: "0001-1", sku: "1111")
    content = product_csv(
      csv_row(product_code: "0002", product_name: "別商品"),
      csv_row(product_code: "0003", product_name: "別商品2", sales_code: "0003-1")
    )

    result = nil
    expect { result = import(content) }.not_to change { Product.count }
    expect(result.imported).to eq(0)
    expect(result.skipped).to eq(2)
    expect(result.errors.map { |e| e[:reason] }.join)
      .to include("別の商品に登録されています")
  end

  it "skips invalid variant rows and imports the valid rows of the group" do
    content = product_csv(
      csv_row,
      csv_row(sales_code: "0001-2", sku: "2222", size: "110", tax_rate: 5),
      csv_row(sales_code: "0001-3", sku: "3333", size: "120",
              mail_delivery: "true", cool_delivery: "true"),
      csv_row(sales_code: "0001-4", sku: "4444", size: "130",
              default_supplier_code: "NO-SUCH")
    )

    result = import(content)

    expect(result.imported).to eq(1)
    expect(result.skipped).to eq(3)
    expect(Product.find_by!(code: "0001").product_variants.count).to eq(1)
    reasons = result.errors.map { |e| e[:reason] }.join
    expect(reasons).to include("消費税率が不正です")
    expect(reasons).to include("メール便対応とクール便は同時に設定できません")
    expect(reasons).to include("既定仕入先コードが存在しません: NO-SUCH")
  end

  it "skips the whole group when header fields are invalid" do
    content = product_csv(
      csv_row(product_name: ""),
      csv_row(product_code: "0002", product_name: "企画名なし",
              product_plan_code: "PLAN-X", sales_code: "0002-1", sku: "2111")
    )

    result = nil
    expect { result = import(content) }.not_to change { Product.count }
    expect(result.imported).to eq(0)
    expect(result.skipped).to eq(2)
    reasons = result.errors.map { |e| e[:reason] }.join
    expect(reasons).to include("商品名が未入力です")
    expect(reasons).to include("商品企画名が未入力です: PLAN-X")
  end

  it "updates an existing plan and clears it when the plan code is blank" do
    plan = ProductPlan.create!(code: "PLAN-1", name: "旧企画")
    create_product_with_distinct_codes(code: "0001", sales_code: "0001-1", sku: "1111",
                                       product_plan: plan)

    result = import(product_csv(csv_row(product_plan_code: "PLAN-1",
                                        product_plan_name: "新企画",
                                        sales_start_on: "2026-04-01")))
    expect(result.imported).to eq(1)
    expect(plan.reload.name).to eq("新企画")
    expect(plan.sales_start_on).to eq(Date.new(2026, 4, 1))

    result = import(product_csv(csv_row))
    expect(result.imported).to eq(1)
    expect(Product.find_by!(code: "0001").product_plan).to be_nil
  end

  it "skips rows with invalid values of each column and keeps the valid row" do
    invalid_rows = [
      { sales_code: "", sku: "9001" },
      { sales_code: "0001-90", sku: "" },
      { sales_code: "0001-1", sku: "9002" },
      { sales_code: "0001-91", sku: "1111" },
      { sales_code: "0001-92", sku: "9003", price: "abc" },
      { sales_code: "0001-93", sku: "9004", price: -1 },
      { sales_code: "0001-94", sku: "9005", tax_rate: "" },
      { sales_code: "0001-95", sku: "9006", category: "" },
      { sales_code: "0001-96", sku: "9007", weight_grams: 0 },
      { sales_code: "0001-97", sku: "9008", packing_type: "" },
      { sales_code: "0001-98", sku: "9009", packing_type: "huge" },
      { sales_code: "0001-99", sku: "9010", mail_delivery: "yes" },
      { sales_code: "0001-100", sku: "9011", volume_rate: 101 },
      { sales_code: "0001-101", sku: "9012", low_stock_threshold: -1 }
    ]
    content = product_csv(csv_row, *invalid_rows.map { |attrs| csv_row(**attrs) })

    result = import(content)

    expect(result.imported).to eq(1)
    expect(result.skipped).to eq(invalid_rows.size)
    expect(Product.find_by!(code: "0001").product_variants.count).to eq(1)
    reasons = result.errors.map { |e| e[:reason] }.join
    expect(reasons).to include("販売用商品CDが未入力です")
    expect(reasons).to include("ファイル内で重複しています")
    expect(reasons).to include("梱包区分が不正です: huge")
    expect(reasons).to include("メール便対応が不正です: yes")
  end

  it "accepts true/1/0 booleans and blank optional fields" do
    content = product_csv(csv_row(color: "", size: "", price: "", volume_rate: "",
                                  low_stock_threshold: "", mail_delivery: "true",
                                  hazardous: "1", fragile: "0", coupon: "true",
                                  subscription_delivery: "1"))

    result = import(content)

    expect(result.imported).to eq(1)
    variant = Product.find_by!(code: "0001").product_variants.sole
    expect(variant.color).to be_nil
    expect(variant.price).to be_nil
    expect(variant.product_registry.volume_rate).to be_nil
    expect(variant.product_registry.mail_delivery).to be(true)
    expect(variant.product_registry.hazardous).to be(true)
    expect(variant.product_registry.fragile).to be(false)
    expect(variant.product_registry.coupon).to be(true)
    expect(variant.product_registry.subscription_delivery).to be(true)
  end

  it "skips groups with invalid plan fields" do
    content = product_csv(
      csv_row(product_code: "", sales_code: "9000-1", sku: "9000"),
      csv_row(product_code: "0002", product_plan_name: "コードなし企画",
              sales_code: "0002-1", sku: "2111"),
      csv_row(product_code: "0003", product_plan_code: "PLAN-A", product_plan_name: "企画A",
              sales_start_on: "2026/03/01", sales_code: "0003-1", sku: "3111"),
      csv_row(product_code: "0004", product_plan_code: "PLAN-B", product_plan_name: "企画B",
              sales_end_on: "not-a-date", sales_code: "0004-1", sku: "4111"),
      csv_row(product_code: "0005", product_plan_code: "PLAN-C", product_plan_name: "企画C",
              sales_start_on: "2026-05-01", sales_end_on: "2026-04-01",
              sales_code: "0005-1", sku: "5111")
    )

    result = nil
    expect { result = import(content) }.not_to change { Product.count }
    expect(result.imported).to eq(0)
    expect(result.skipped).to eq(5)
    reasons = result.errors.map { |e| e[:reason] }.join
    expect(reasons).to include("商品コードが未入力です")
    expect(reasons).to include("商品企画コードが未入力です")
    expect(reasons).to include("販売開始日が不正です")
    expect(reasons).to include("販売終了日が不正です")
    expect(reasons).to include("販売終了日は販売開始日以降")
  end

  it "rolls back the whole group when saving fails validation" do
    content = product_csv(
      csv_row(product_plan_code: "PLAN-X", product_plan_name: "企画X"),
      csv_row(product_plan_code: "PLAN-X", product_plan_name: "企画X",
              sales_code: "0001-2", sku: "2222")
    )

    result = nil
    expect { result = import(content) }.not_to change { Product.count }
    expect(result.imported).to eq(0)
    expect(result.skipped).to eq(2)
    expect(result.errors.first[:reason]).to include("同じ色・サイズ")
    expect(ProductPlan.find_by(code: "PLAN-X")).to be_nil
  end

  it "reports missing headers and imports nothing" do
    result = nil
    expect { result = import("product_code,product_name\n0001,洋服\n") }
      .not_to change { Product.count }
    expect(result.imported).to eq(0)
    expect(result.errors.first[:reason]).to include("ヘッダーが不足しています")
  end

  it "upload creates a product_csv_import batch and the job imports it" do
    file = Tempfile.new([ "products", ".csv" ])
    file.write(product_csv(csv_row))
    file.rewind

    post import_products_path,
         params: { file: Rack::Test::UploadedFile.new(file.path, "text/csv") }
    batch = BatchRun.last
    expect(batch.kind).to eq("product_csv_import")
    expect(batch.kind_label).to eq("商品CSV取り込み")

    expect { ProductCsvImportJob.perform_now(batch.id) }
      .to change { Product.count }.by(1)
    expect(batch.reload.status).to eq("completed")
    expect(batch.success_count).to eq(1)
  ensure
    file&.close!
  end

  it "skips a row whose sales_code and sku point to different variants" do
    create_product_with_distinct_codes(code: "0001", sales_code: "0001-1", sku: "1111")
    create_product_with_distinct_codes(code: "0002", sales_code: "0002-1", sku: "2222")

    result = import(product_csv(csv_row(sku: "2222")))

    expect(result.imported).to eq(0)
    expect(result.skipped).to eq(1)
    expect(result.errors.first[:reason]).to include("別の商品特性を指しています")
  end

  it "exports products as variant rows in the import format and round-trips" do
    plan = ProductPlan.create!(code: "2026-SPRING", name: "2026春物",
                               sales_start_on: Date.new(2026, 3, 1),
                               sales_end_on: Date.new(2026, 5, 31))
    create_product_with_distinct_codes(code: "0001", sales_code: "0001-1", sku: "1111",
                                       name: "洋服", price: 1500, color: "白", size: "100",
                                       category: "衣類", weight_grams: 300,
                                       product_plan: plan,
                                       default_supplier: suppliers(:sup_one))

    get export_products_path, params: { code: "0001" }
    expect(response).to have_http_status(:success)
    expect(response.headers["Content-Disposition"]).to include("products_")

    table = CSV.parse(response.body, headers: true)
    expect(table.headers).to eq(Products::ProductCsvImporter::HEADERS)
    expect(table.size).to eq(1)
    expect(table.first["product_code"]).to eq("0001")
    expect(table.first["sales_code"]).to eq("0001-1")
    expect(table.first["sku"]).to eq("1111")

    result = import(response.body)
    expect(result.imported).to eq(1)
    expect(result.skipped).to eq(0)
  end

  it "requires create permission for import and read permission for export", :unauthenticated do
    sign_in_as(create_user_with_screens([ "products" ], operations: %w[read]))

    get import_products_path
    expect(response).to have_http_status(:forbidden)

    get export_products_path
    expect(response).to have_http_status(:success)
  end

  it "records audit logs under the products feature when run as a batch" do
    batch = BatchRun.create!(kind: "product_csv_import", total_count: 1,
                             payload: product_csv(csv_row))

    expect { ProductCsvImportJob.perform_now(batch.id) }
      .to change { AuditLog.where(feature: "products").count }.by_at_least(1)
  end
end
