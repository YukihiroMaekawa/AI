# frozen_string_literal: true

# 注文CSVの一括取り込み。
# 同じ注文番号の行は1つの注文（ヘッダー）にまとめ、各行が注文明細になる。
# ヘッダー項目（お届け先・配送予定日など）はグループの先頭行の値を使う。
# ステータスはCSVの列に含めない（取り込んだ注文は全件 pending で登録される）。
# 顧客コード（customer_code）と使用ポイント（used_points）は必須列で、
# 顧客コード列のない旧フォーマットはフォーマットエラーとして取り込まない
# 支払い方法（payment_method）も必須列・必須項目で、空欄のグループは取り込まない。
# （未リリースのため旧フォーマットとの互換は保たない）。
# status 列を含むCSVも同様にフォーマットエラーにする。
# 取り込みの骨格は BaseCsvImporter が担い、ここは注文固有の差分だけを持つ。
class Orders::OrderCsvImporter < BaseCsvImporter
  HEADERS = %w[
    order_number customer_code used_points sales_code quantity recipient_name
    recipient_address recipient_phone delivery_date payment_method delivery_time_slot
    recipient_latitude recipient_longitude
  ].freeze
  OPTIONAL_HEADERS = %w[delivery_time_slot recipient_latitude recipient_longitude].freeze

  # グループ化のキーになる番号列
  GROUP_KEY = "order_number"
  VARIANT_CODE_HEADER = "sales_code"
  VARIANT_CODE_ATTRIBUTE = :sales_code
  VARIANT_CODE_LABEL = "販売用商品CD"

  # 廃止した列（含まれていたらフォーマットエラーにする）
  FORBIDDEN_HEADERS = %w[status].freeze

  TEMPLATE_ROWS = [
    [ "ORD-2026-001", "CUS-001", 0, "SKU-001", 3, "山田太郎", "東京都千代田区1-1-1", "090-0000-0000", "2026-12-01", "credit_card", "", "", "" ],
    [ "ORD-2026-001", "CUS-001", 0, "SKU-002", 2, "山田太郎", "東京都千代田区1-1-1", "090-0000-0000", "2026-12-01", "credit_card", "", "", "" ]
  ].freeze

  private

  # 顧客コードと既存注文番号を一括で引いておく（グループごとの検索を避ける）
  def preload_references(table)
    @customers_by_code = Customer.where(code: column_values(table, "customer_code")).index_by(&:code)
    @existing_order_numbers =
      Order.where(order_number: column_values(table, GROUP_KEY)).pluck(:order_number).to_set
  end

  def duplicate_record?(first_row)
    @existing_order_numbers.include?(first_row["order_number"].to_s.strip)
  end

  def duplicate_reason(first_row)
    "注文番号が重複しています: #{first_row['order_number']}"
  end

  # 行ごとに販売用商品CDと個数を検証し、product_variant => 合計個数 を返す。
  # 検証に失敗した行はスキップとして記録する。
  def collect_lines(rows, result)
    quantities = {}
    validated_rows(rows, result).each do |variant, quantity|
      quantities[variant] = (quantities[variant] || 0) + quantity
    end
    quantities
  end

  # ヘッダー項目はグループの先頭行から、明細は集計済みの数量から組み立てる。
  # 顧客コードが存在しない・使用ポイントが不正なグループはスキップする
  def build_record(first_row, quantities, result, first_line)
    customer = resolve_customer(first_row, quantities, result, first_line)
    return nil if customer.nil?

    used_points = parse_used_points(first_row["used_points"])
    if used_points.nil?
      skip_group(result, quantities.size, first_line,
                 "使用ポイントが不正です: #{first_row['used_points']}")
      return nil
    end

    payment_method = parse_payment_method(first_row["payment_method"])
    if payment_method == :blank
      skip_group(result, quantities.size, first_line, "支払い方法が未入力です")
      return nil
    end
    if payment_method == :invalid
      skip_group(result, quantities.size, first_line,
                 "支払い方法が不正です: #{first_row['payment_method']}")
      return nil
    end

    build_order(first_row, quantities, customer, used_points, payment_method)
  end

  # 顧客コードから顧客を解決する（存在しなければスキップとして記録し nil）
  def resolve_customer(first_row, quantities, result, first_line)
    customer_code = first_row["customer_code"].to_s.strip
    customer = @customers_by_code[customer_code]
    return customer if customer

    skip_group(result, quantities.size, first_line,
               "顧客コードが存在しません: #{customer_code}")
    nil
  end

  def build_order(first_row, quantities, customer, used_points, payment_method)
    order = Order.new(
      customer: customer,
      used_points: used_points,
      order_number: first_row["order_number"].to_s.strip,
      recipient_name: first_row["recipient_name"].to_s.strip,
      recipient_address: first_row["recipient_address"].to_s.strip,
      recipient_phone: first_row["recipient_phone"].to_s.strip,
      delivery_date: first_row["delivery_date"].to_s.strip,
      delivery_time_slot: first_row["delivery_time_slot"].to_s.strip,
      recipient_latitude: first_row["recipient_latitude"].to_s.strip,
      recipient_longitude: first_row["recipient_longitude"].to_s.strip,
      payment_method: payment_method
    )
    quantities.each do |variant, quantity|
      order.order_lines.build(product_variant: variant, quantity: quantity)
    end
    order
  end

  # 支払い方法は必須。空欄は :blank、定義外の値は :invalid とし、
  # どちらもグループごとスキップする
  def parse_payment_method(value)
    text = value.to_s.strip
    return :blank if text.empty?

    Order::PAYMENT_METHODS.key?(text) ? text : :invalid
  end

  # 使用ポイントは空欄を0とし、0以上の整数だけを受け付ける
  def parse_used_points(value)
    points, error = parse_integer(value, "使用ポイント", range: 0..)
    return nil if error

    points || 0
  end
end
