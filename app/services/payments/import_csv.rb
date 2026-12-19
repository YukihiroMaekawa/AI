# frozen_string_literal: true

require "csv"

# 入金CSVを行単位で永続化する。CSV形式の不整合はファイル全体の失敗にし、
# 値の妥当性は個々の行の処理で判定する。
class Payments::ImportCsv
  HEADERS = %i[unique_key order_number amount received_at].freeze

  def self.call(payment_import_file:, batch_run:, contents:)
    rows = CSV.parse(
      contents,
      headers: true,
      header_converters: ->(header) { header.to_s.delete_prefix("\uFEFF").strip.downcase.to_sym }
    )
    headers = rows.headers
    missing_headers = HEADERS - headers
    raise ArgumentError, "CSVの必須項目がありません: #{missing_headers.join(', ')}" if missing_headers.any?

    PaymentImportRow.transaction do
      rows.each_with_index.filter_map do |row, index|
        raw_data = row.to_h.transform_keys(&:to_s)
        next if raw_data.values.all?(&:blank?)

        import_row = payment_import_file.payment_import_rows.find_or_create_by!(
          line_number: index + 2
        ) do |record|
          record.batch_run = batch_run
          record.payment_method = payment_import_file.payment_method
          record.raw_data = raw_data
          record.status = "pending"
        end
        next unless import_row.status == "pending"

        import_row.update!(batch_run: batch_run) unless import_row.batch_run_id == batch_run.id
        import_row
      end
    end
  end
end
