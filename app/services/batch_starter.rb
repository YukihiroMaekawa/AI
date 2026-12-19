# frozen_string_literal: true

# バッチ処理の開始を共通化する。
# 「BatchRun レコードを作成 → ジョブを投入」を1か所にまとめ、
# 呼び出し側は作成されたバッチへのリダイレクトだけを行う。
# 対象件数は投入時点では正確ではないためここでは書かず、
# 実行時に対象を取った時点で各ジョブが書く（BatchJob#record_total_count）。
class BatchStarter
  # broadcaster はテストでダブルに差し替えられるよう注入可能にする
  def self.call(kind:, job:, input: {}, payload: nil,
                  broadcaster: BatchRunBroadcaster.new)
    batch = nil
    # レコード作成とジョブ投入を1トランザクションにし、投入だけ失敗して
    # 「永遠に待機中のバッチ」が残らないようにする（GoodJob は同一DB書き込み）
    BatchRun.transaction do
      batch = BatchRun.create!(
        kind: kind,
        input: input,
        payload: payload
      )
      job.perform_later(batch.id)
    end
    # 受付（待機中）をバッチ管理画面へリアルタイム配信する
    broadcaster.call(batch)
    batch
  end
end
