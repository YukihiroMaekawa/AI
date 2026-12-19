# frozen_string_literal: true

require "rails_helper"
require "csv"

RSpec.describe "CSV exports" do
  # ファイル名の日付は実行時刻で決まるため、深夜0時跨ぎで期待値がずれないよう固定する
  around { |example| travel_to(Time.zone.local(2026, 12, 12, 12, 0, 0)) { example.run } }

  def parsed_csv
    CSV.parse(response.body, headers: true)
  end

  def expected_filename(prefix)
    "#{prefix}_#{Time.zone.today.strftime('%Y%m%d')}.csv"
  end

  describe "orders export" do
    context "without filters" do
      before { get export_orders_path }

      it "responds with a CSV download" do
        expect(response).to have_http_status(:success)
        expect(response.media_type).to eq("text/csv")
        expect(response.headers["Content-Disposition"]).to include(expected_filename("orders"))
      end

      it "uses the import format headers without a status column" do
        expect(parsed_csv.headers)
          .to eq(%w[order_number customer_code used_points sales_code quantity
                    recipient_name recipient_address recipient_phone delivery_date payment_method
                    delivery_time_slot recipient_latitude recipient_longitude])
        expect(parsed_csv.headers).not_to include("status")
      end

      it "exports all orders as line-level rows" do
        table = parsed_csv
        expect(table.size).to eq(3)
        first = table.first
        expect(first["order_number"]).to eq("ORD-2026-001")
        expect(first["customer_code"]).to eq("CUS-001")
        expect(first["used_points"]).to eq("10")
        expect(first["sales_code"]).to eq("SKU-001")
        expect(first["quantity"]).to eq("3")
      end

      it "includes the recipient and delivery date of each order" do
        first = parsed_csv.first
        expect(first["recipient_name"]).to eq("山田太郎")
        expect(first["recipient_address"]).to eq("東京都千代田区1-1-1")
        expect(first["recipient_phone"]).to eq("090-0000-0001")
        expect(first["delivery_date"]).to eq("2026-12-01")
        expect(first["payment_method"]).to eq("credit_card")
        expect(first["delivery_time_slot"]).to be_nil
      end

      it "exports the delivery time preference" do
        orders(:ord_001).update!(delivery_time_slot: "morning")

        get export_orders_path

        expect(parsed_csv.first["delivery_time_slot"]).to eq("morning")
      end
    end

    it "reflects the order list filters" do
      get export_orders_path, params: { status: "shipped" }
      expect(parsed_csv.map { |row| row["order_number"] }).to eq(%w[ORD-2026-002])

      get export_orders_path, params: { product_variant_id: product_variants(:one).id }
      expect(parsed_csv.map { |row| row["order_number"] }).to eq(%w[ORD-2026-001 ORD-2026-003])

      get export_orders_path, params: { delivery_from: "2026-12-02", delivery_to: "2026-12-05" }
      expect(parsed_csv.map { |row| row["order_number"] }).to eq(%w[ORD-2026-002])
    end

    it "exports every matching record without pagination" do
      21.times do |i|
        create_order_with_line(order_number: format("ORD-EXP-%03d", i),
                               product: products(:one), quantity: 1)
      end

      get export_orders_path, params: { order_number: "ORD-EXP" }
      expect(parsed_csv.size).to eq(21)
    end
  end

  describe "inbound schedules export" do
    context "without filters" do
      before { get export_inbound_schedules_path }

      it "responds with a CSV download" do
        expect(response).to have_http_status(:success)
        expect(response.media_type).to eq("text/csv")
        expect(response.headers["Content-Disposition"])
          .to include(expected_filename("inbound_schedules"))
      end

      it "uses the import format headers" do
        expect(parsed_csv.headers)
          .to eq(%w[schedule_number supplier_code warehouse_code
                    scheduled_date sku quantity])
      end

      it "exports all schedules as line-level rows" do
        table = parsed_csv
        expect(table.size).to eq(3)
        first = table.first
        expect(first["schedule_number"]).to eq("INB-2026-001")
        expect(first["supplier_code"]).to eq("SUP-001")
        expect(first["warehouse_code"]).to eq("MAIN")
        expect(first["scheduled_date"]).to eq("2026-12-15")
        expect(first["sku"]).to eq("SKU-001")
        expect(first["quantity"]).to eq("10")
        expect(table.map { |row| row["sku"] }).to eq(%w[SKU-001 SKU-002 SKU-001])
      end
    end

    it "reflects the inbound schedule list filters" do
      get export_inbound_schedules_path, params: { status: "received" }
      expect(parsed_csv.map { |row| row["schedule_number"] }).to eq(%w[INB-2026-002])

      get export_inbound_schedules_path, params: { supplier_id: suppliers(:sup_two).id }
      expect(parsed_csv.map { |row| row["schedule_number"] }).to eq(%w[INB-2026-002])
    end
  end

  describe "stocks export" do
    context "without filters" do
      before { get export_stocks_path }

      it "responds with a CSV download" do
        expect(response).to have_http_status(:success)
        expect(response.media_type).to eq("text/csv")
        expect(response.headers["Content-Disposition"]).to include(expected_filename("stocks"))
      end

      it "exports all stocks per shelf with quantities" do
        table = parsed_csv
        expect(table.headers)
          .to eq(%w[warehouse_code location_code shelf_code sku
                    lot_number expiry_date quantity allocated_quantity
                    available_quantity expired_quantity])
        expect(table.size).to eq(3)
        first = table.first
        expect(first["warehouse_code"]).to eq("MAIN")
        expect(first["location_code"]).to eq("A001")
        expect(first["shelf_code"]).to eq("001")
        expect(first["sku"]).to eq("SKU-001")
        expect(first["quantity"]).to eq("10")
        expect(first["allocated_quantity"]).to eq("0")
        expect(first["available_quantity"]).to eq("10")
      end

      it "includes the lot number, expiry date and expired quantity" do
        first = parsed_csv.first
        expect(first["lot_number"]).to eq("LOT-20260101-000001")
        expect(first["expiry_date"]).to be_nil
        expect(first["expired_quantity"]).to eq("0")
      end
    end

    it "includes the lot number and expiry date of each lot" do
      stocks(:a_002).update!(expiry_date: Date.new(2027, 3, 31), expired_quantity: 5)

      get export_stocks_path, params: { code: "SKU-001" }
      row = parsed_csv.find { |r| r["shelf_code"] == "002" }
      expect(row["lot_number"]).to eq("LOT-20260101-000002")
      expect(row["expiry_date"]).to eq("2027-03-31")
      expect(row["expired_quantity"]).to eq("5")
    end

    it "subtracts allocated quantity from available quantity" do
      stocks(:a_001).update!(allocated_quantity: 4)

      get export_stocks_path, params: { code: "SKU-001" }
      row = parsed_csv.find { |r| r["shelf_code"] == "001" }
      expect(row["allocated_quantity"]).to eq("4")
      expect(row["available_quantity"]).to eq("6")
    end

    it "reflects the stock list filters" do
      get export_stocks_path, params: { warehouse_id: warehouses(:sub).id }
      expect(parsed_csv.size).to eq(0)

      get export_stocks_path, params: { location_id: locations(:a002).id }
      expect(parsed_csv.map { |row| row["sku"] }).to eq(%w[SKU-002])
    end
  end
end
