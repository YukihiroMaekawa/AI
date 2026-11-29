# frozen_string_literal: true

# 伝票出力ジョブ（US-13）。箱割り番号（PackingRun）ごとに伝票PDFを保存先フォルダへ
# 書き出し、結果をバッチ履歴に残す。失敗した run は未出力のまま残り、一覧から再実行できる。
class SlipExportJob < ApplicationJob
  queue_as :default

  def perform(batch_run_id)
    batch = BatchRun.find(batch_run_id)
    batch.start!

    details = []
    success = 0
    failure = 0
    Array(batch.input["packing_run_ids"]).map(&:to_i).each do |run_id|
      run = PackingRun.find_by(id: run_id)
      if run.nil?
        details << { "label" => "箱割り番号 #{run_id}", "ok" => false, "reason" => "対象が見つかりません" }
        failure += 1
        next
      end
      if run.exported?
        details << { "label" => "箱割り番号 #{run.id}", "ok" => false, "reason" => "出力済みのためスキップしました" }
        failure += 1
        next
      end

      begin
        count = SlipExporter.new(run).export!
        details << { "label" => "箱割り番号 #{run.id}", "ok" => true,
                     "reason" => "#{count}枚の伝票を出力しました" }
        success += 1
      rescue => e
        details << { "label" => "箱割り番号 #{run.id}", "ok" => false, "reason" => e.message }
        failure += 1
      end
    end
    batch.finish!(success_count: success, failure_count: failure, details: details)
  rescue => e
    batch&.fail!(e)
    raise
  end
end
