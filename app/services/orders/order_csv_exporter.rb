# frozen_string_literal: true

# 注文CSVのエクスポート。
# 列定義は注文CSV取り込み（Orders::OrderCsvImporter::HEADERS）と同一で、取り込んだ
# CSVをそのまま取り込み直せる往復可能な形にする。
# ステータスは取り込み対象に含まれないため出力しない（入庫予定と同じ作法）。
# 注文1件につき明細行単位で1行ずつ出す（取り込みのグループ化と対になる）。
class Orders::OrderCsvExporter < BaseCsvExporter
  HEADERS = Orders::OrderCsvImporter::HEADERS

  private

  def rows_for(order)
    # 出力順を安定させるため、明細は販売用商品CD順に並べる
    order.order_lines.sort_by { |line| line.product_variant.sales_code }.map do |line|
      [
        order.order_number, order.customer.code, order.used_points,
        line.product_variant.sales_code, line.quantity,
        order.recipient_name, order.recipient_address, order.recipient_phone,
        order.delivery_date.to_s, order.payment_method, order.delivery_time_slot,
        order.recipient_latitude&.to_s("F"), order.recipient_longitude&.to_s("F")
      ]
    end
  end
end
