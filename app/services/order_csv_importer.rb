# frozen_string_literal: true

require "csv"

class OrderCsvImporter
  HEADERS = %w[
    order_number product_code quantity recipient_name
    recipient_address recipient_phone delivery_date status
  ].freeze

  Result = Struct.new(:imported, :skipped, :errors, keyword_init: true)

  def self.template_csv
    CSV.generate do |csv|
      csv << HEADERS
      csv << [ "ORD-2026-001", "SKU-001", 3, "山田太郎", "東京都千代田区1-1-1", "090-0000-0000", "2026-12-01", "pending" ]
    end
  end

  def import(content)
    result = Result.new(imported: 0, skipped: 0, errors: [])
    text = content.to_s.dup.force_encoding(Encoding::UTF_8).scrub.sub("\uFEFF", "")
    table = CSV.parse(text, headers: true)

    missing = HEADERS - (table.headers || []).compact
    unless missing.empty?
      result.errors << { line: 1, reason: "ヘッダーが不足しています: #{missing.join(', ')}" }
      return result
    end

    table.each.with_index(2) do |row, line|
      import_row(row, line, result)
    end
    result
  rescue CSV::MalformedCSVError, ArgumentError => e
    result ||= Result.new(imported: 0, skipped: 0, errors: [])
    result.errors << { line: 0, reason: "CSVを読み取れませんでした: #{e.message}" }
    result
  end

  private

  def import_row(row, line, result)
    product = Product.find_by(code: row["product_code"].to_s.strip)
    if product.nil?
      result.skipped += 1
      result.errors << { line: line, reason: "商品コードが存在しません: #{row['product_code']}" }
      return
    end

    order = Order.new(
      order_number: row["order_number"].to_s.strip,
      product: product,
      quantity: row["quantity"].to_s.strip,
      recipient_name: row["recipient_name"].to_s.strip,
      recipient_address: row["recipient_address"].to_s.strip,
      recipient_phone: row["recipient_phone"].to_s.strip,
      delivery_date: row["delivery_date"].to_s.strip,
      status: row["status"].to_s.strip.presence || "pending"
    )

    if order.save
      result.imported += 1
    else
      result.skipped += 1
      result.errors << { line: line, reason: order.errors.full_messages.join("、") }
    end
  end
end
