# frozen_string_literal: true

# 注文CSVの一括取り込み。
# 同じ注文番号の行は1つの注文（ヘッダー）にまとめ、各行が注文明細になる。
# ヘッダー項目（お届け先・配送予定日など）はグループの先頭行の値を使う。
# ステータスはCSVの列に含めない（取り込んだ注文は全件 pending で登録される）。
# 旧フォーマットの status 列を含むCSVはフォーマットエラーとして取り込まない
# （未リリースのため旧フォーマットとの互換は保たない）。
# 取り込みの骨格は BaseCsvImporter が担い、ここは注文固有の差分だけを持つ。
class OrderCsvImporter < BaseCsvImporter
  HEADERS = %w[
    order_number product_code quantity recipient_name
    recipient_address recipient_phone delivery_date
  ].freeze

  # グループ化のキーになる番号列
  GROUP_KEY = "order_number"

  # 廃止した列（含まれていたらフォーマットエラーにする）
  FORBIDDEN_HEADERS = %w[status].freeze

  TEMPLATE_ROWS = [
    [ "ORD-2026-001", "SKU-001", 3, "山田太郎", "東京都千代田区1-1-1", "090-0000-0000", "2026-12-01" ],
    [ "ORD-2026-001", "SKU-002", 2, "山田太郎", "東京都千代田区1-1-1", "090-0000-0000", "2026-12-01" ]
  ].freeze

  private

  def duplicate_record?(first_row)
    Order.exists?(order_number: first_row["order_number"].to_s.strip)
  end

  def duplicate_reason(first_row)
    "注文番号が重複しています: #{first_row['order_number']}"
  end

  # 行ごとに商品と個数を検証し、product => 合計個数 を返す（同じ商品の行は合算）。
  # 検証に失敗した行はスキップとして記録する。
  def collect_lines(rows, result)
    quantities = {}
    validated_rows(rows, result).each do |product, quantity|
      quantities[product] = (quantities[product] || 0) + quantity
    end
    quantities
  end

  # ヘッダー項目はグループの先頭行から、明細は集計済みの数量から組み立てる
  def build_record(first_row, quantities, _result, _first_line)
    order = Order.new(
      order_number: first_row["order_number"].to_s.strip,
      recipient_name: first_row["recipient_name"].to_s.strip,
      recipient_address: first_row["recipient_address"].to_s.strip,
      recipient_phone: first_row["recipient_phone"].to_s.strip,
      delivery_date: first_row["delivery_date"].to_s.strip
    )
    quantities.each do |product, quantity|
      order.order_lines.build(product: product, quantity: quantity)
    end
    order
  end
end
