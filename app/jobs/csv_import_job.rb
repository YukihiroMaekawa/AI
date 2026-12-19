# frozen_string_literal: true

# CSV取り込みのワーカ処理（注文・入庫予定・商品で共用）。CSV本文はバッチ履歴の
# payload に保持する。使うインポーターは importer_class で差し替える
# （入庫予定用・商品用は各サブクラスが差し替える）。
class CsvImportJob < ApplicationJob
  queue_as :default

  class_attribute :importer_class, default: Orders::OrderCsvImporter

  private

  def run_batch(batch)
    # 対象件数はCSVのデータ行数。実行時に数えて書く
    record_total_count(batch, self.class.importer_class.data_row_count(batch.payload.to_s))
    result = self.class.importer_class.call(batch.payload.to_s)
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
