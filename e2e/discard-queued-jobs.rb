# frozen_string_literal: true

# E2Eテスト用: 未実行のGoodJobジョブを全て破棄する。
# 実行: bin/rails runner -e test e2e/discard-queued-jobs.rb
# （worker-batches.spec.ts がワーカー起動前に呼ぶ）
#
# ワーカーを起動すると、他のspecが開始して待機中のまま残っているバッチや
# Webhook配送まで処理してしまい、共有DBの状態が実行順に依存して変わる。
# ワーカー連動specが検証したいのは自分で開始したバッチの完了だけなので、
# 起動前に既存の未実行ジョブを破棄し、ワーカーが触る対象を自分の分に限る。
# BatchRunやWebhookDeliveryのレコード自体は残るため、履歴表示は壊れない。

discarded = 0
GoodJob::Job.where(finished_at: nil).find_each do |job|
  job.discard_job("E2E: discarded before starting the worker-batches worker")
  discarded += 1
end
puts "discarded queued jobs: #{discarded}"
