# frozen_string_literal: true

# CSV取り込みのワーカ処理（注文・入庫予定で共用）。CSV本文はバッチ履歴の
# payload に保持する。使うインポーターは importer_class で差し替える
# （入庫予定用は InboundCsvImportJob が差し替えたサブクラス）。
class CsvImportJob < ApplicationJob
  queue_as :default

  class_attribute :importer_class, default: Orders::OrderCsvImporter

  private

  def run_batch(batch)
    result = self.class.importer_class.new.call(batch.payload.to_s)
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
