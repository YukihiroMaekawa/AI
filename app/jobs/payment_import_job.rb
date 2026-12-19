# frozen_string_literal: true

# GCSの入金CSVを行単位で取り込む。再実行時は指定された失敗行だけを処理する。
class PaymentImportJob < ApplicationJob
  queue_as :default

  class_attribute :storage_client_class, default: Payments::ImportStorageClient

  private

  def run_batch(batch)
    rows = if batch.input["row_ids"].present?
             PaymentImportRow.where(id: batch.input["row_ids"], status: "failed")
           else
             import_file(batch)
           end
    rows = rows.to_a
    record_total_count(batch, rows.length)

    details, success, failure = collect_results(
      rows,
      rescue_classes: [ BatchJob::ItemFailure ],
      label: ->(row) { row.label }
    ) do |row|
      Payments::ImportRow.call(row)
    end
    details.each_with_index do |detail, index|
      detail["row_id"] = rows[index].id
    end
    batch.finish!(success_count: success, failure_count: failure, details: details)
  end

  def import_file(batch)
    file = PaymentImportFile.find(batch.input.fetch("file_id"))
    contents = self.class.storage_client_class.new.read(file.object_key)
    Payments::ImportCsv.call(payment_import_file: file, batch_run: batch, contents: contents)
  end
end
