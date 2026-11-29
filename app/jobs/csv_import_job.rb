# frozen_string_literal: true

# 注文CSV取り込みのワーカ処理。CSV本文はバッチ履歴の payload に保持する。
class CsvImportJob < ApplicationJob
  queue_as :default

  private

  def run_batch(batch)
    result = OrderCsvImporter.new.import(batch.payload.to_s)
    details = result.errors.map do |e|
      { "label" => "#{e[:line]}行目", "ok" => false, "reason" => e[:reason] }
    end
    batch.finish!(
      success_count: result.imported,
      failure_count: result.skipped,
      details: details
    )
  end
end
