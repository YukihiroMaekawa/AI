# frozen_string_literal: true

# 伝票出力ジョブ（US-13）。箱割り番号（PackingRun）ごとに伝票PDFを保存先フォルダへ
# 書き出し、結果をバッチ履歴に残す。失敗した run は未出力のまま残り、一覧から再実行できる。
class SlipExportJob < ApplicationJob
  queue_as :default

  private

  def run_batch(batch)
    ids = Array(batch.input["packing_run_ids"]).map(&:to_i)
    details, success, failure = collect_results(
      ids,
      rescue_classes: [ StandardError ],
      label: ->(run_id) { "箱割り番号 #{run_id}" }
    ) do |run_id|
      run = PackingRun.find_by(id: run_id)
      raise ItemFailure, "対象が見つかりません" if run.nil?
      raise ItemFailure, "出力済みのためスキップしました" if run.exported?

      count = SlipExporter.new(run).export!
      "#{count}枚の伝票を出力しました"
    end
    batch.finish!(success_count: success, failure_count: failure, details: details)
  end
end
