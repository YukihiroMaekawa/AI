# frozen_string_literal: true

require "rails_helper"
require "csv"

# CSV入口の対策（数式インジェクション・取り込み上限・コード解決の一括化）
RSpec.describe "CSV entry guards" do
  describe "export formula escaping" do
    it "prefixes formula-leading string cells with a single quote" do
      order = create_order_with_line(
        order_number: "ORD-FORMULA-1", product: products(:one), quantity: 1,
        recipient_name: "=2+5", recipient_address: "+81-90-0000-0000",
        recipient_phone: "@SUM(A1:A10)"
      )

      row = CSV.parse(Orders::OrderCsvExporter.call(Order.where(id: order.id)), headers: true).first

      expect(row["recipient_name"]).to eq("'=2+5")
      expect(row["recipient_address"]).to eq("'+81-90-0000-0000")
      expect(row["recipient_phone"]).to eq("'@SUM(A1:A10)")
    end

    it "escapes leading whitespace before a formula character and tab-leading cells" do
      order = create_order_with_line(
        order_number: "ORD-FORMULA-2", product: products(:one), quantity: 1,
        recipient_name: " =2+5", recipient_address: "\t=2+5"
      )

      row = CSV.parse(Orders::OrderCsvExporter.call(Order.where(id: order.id)), headers: true).first

      expect(row["recipient_name"]).to eq("' =2+5")
      expect(row["recipient_address"]).to eq("'\t=2+5")
    end

    it "does not escape negative numeric cells or ordinary strings" do
      stocks(:a_001).update_columns(allocated_quantity: 16)

      row = CSV.parse(Inventory::StockCsvExporter.call(Stock.where(id: stocks(:a_001).id)),
                      headers: true).first

      expect(row["available_quantity"]).to eq("-6")
      expect(row["sku"]).to eq("SKU-001")
    end
  end

  describe "import limits" do
    def order_csv(rows)
      header = Orders::OrderCsvImporter::HEADERS.join(",")
      body = rows.map do |number|
        "#{number},CUS-001,0,SKU-001,1,CSV太郎,東京都千代田区1-1-1,,2026-12-20,credit_card"
      end
      ([ header ] + body).join("\n") + "\n"
    end

    it "rejects a file over the size limit without importing" do
      content = order_csv([ "ORD-LIMIT-1" ]) + ("x" * BaseCsvImporter::MAX_FILE_BYTES)

      result = nil
      expect { result = Orders::OrderCsvImporter.new.call(content) }
        .not_to change { Order.count }
      expect(result.imported).to eq(0)
      expect(result.errors.first[:reason]).to include("CSVファイルが大きすぎます")
    end

    it "rejects a file over the data row limit without importing" do
      stub_const("BaseCsvImporter::MAX_DATA_ROWS", 2)
      content = order_csv(%w[ORD-LIMIT-2 ORD-LIMIT-3 ORD-LIMIT-4])

      result = nil
      expect { result = Orders::OrderCsvImporter.new.call(content) }
        .not_to change { Order.count }
      expect(result.imported).to eq(0)
      expect(result.errors.first[:reason]).to include("データ行数が多すぎます")
    end

    it "imports a file at the data row limit" do
      stub_const("BaseCsvImporter::MAX_DATA_ROWS", 2)
      content = order_csv(%w[ORD-LIMIT-5 ORD-LIMIT-6])

      result = Orders::OrderCsvImporter.new.call(content)

      expect(result.imported).to eq(2)
    end
  end

  describe "bulk code resolution" do
    it "resolves products and customers with one query each regardless of row count" do
      header = Orders::OrderCsvImporter::HEADERS.join(",")
      body = (1..20).map do |i|
        format("ORD-BULK-%03d,CUS-001,0,SKU-001,1,CSV太郎,東京都千代田区1-1-1,,2026-12-20,credit_card", i)
      end
      content = ([ header ] + body).join("\n") + "\n"

      product_queries = 0
      customer_queries = 0
      counter = lambda do |event|
        sql = event.payload[:sql].to_s
        product_queries += 1 if sql.match?(/FROM "products"/)
        customer_queries += 1 if sql.match?(/FROM "customers"/)
      end
      result = nil
      ActiveRecord::Base.connection.clear_query_cache
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
        result = Orders::OrderCsvImporter.new.call(content)
      end

      expect(result.imported).to eq(20)
      expect(product_queries).to eq(1)
      # 顧客は一括解決の1回だけ（ポイント残高の更新は UPDATE のため数えない）
      expect(customer_queries).to eq(1)
    end
  end
end
