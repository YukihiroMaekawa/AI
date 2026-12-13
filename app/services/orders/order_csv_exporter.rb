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
    # 出力順を安定させるため、明細は商品コード順に並べる
    order.order_lines.sort_by { |line| line.product.code }.map do |line|
      [
        order.order_number, order.customer.code, order.used_points,
        line.product.code, line.quantity,
        order.recipient_name, order.recipient_address, order.recipient_phone,
        order.delivery_date.to_s
      ]
    end
  end
end
