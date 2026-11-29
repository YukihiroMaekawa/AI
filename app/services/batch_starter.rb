# frozen_string_literal: true

# バッチ処理の開始を共通化する。
# 「BatchRun レコードを作成 → ジョブを投入」を1か所にまとめ、
# 呼び出し側は作成されたバッチへのリダイレクトだけを行う。
class BatchStarter
  def self.start!(kind:, job:, total_count:, input: {}, payload: nil)
    batch = BatchRun.create!(
      kind: kind,
      total_count: total_count,
      input: input,
      payload: payload
    )
    job.perform_later(batch.id)
    batch
  end
end
