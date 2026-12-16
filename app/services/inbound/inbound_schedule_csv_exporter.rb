# frozen_string_literal: true

# 入庫予定CSVのエクスポート。
# 列定義は入庫予定CSV取り込み（Inbound::InboundCsvImporter::HEADERS）と同一で、
# 取り込んだCSVをそのまま取り込み直せる往復可能な形にする。
# 入庫予定1件につき明細行単位で1行ずつ出す（取り込みのグループ化と対になる）。
# ステータスは取り込み対象に含まれないため出力しない。
class Inbound::InboundScheduleCsvExporter < BaseCsvExporter
  HEADERS = Inbound::InboundCsvImporter::HEADERS

  private

  def rows_for(schedule)
    # 出力順を安定させるため、明細はSKU順に並べる
    schedule.inbound_schedule_lines.sort_by { |line| line.product_variant.sku }.map do |line|
      [
        schedule.schedule_number, schedule.supplier.code, schedule.warehouse.code,
        schedule.scheduled_date.to_s, line.product_variant.sku, line.quantity
      ]
    end
  end
end
