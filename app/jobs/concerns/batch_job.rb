# frozen_string_literal: true

# バッチジョブ共通の外枠。
# BatchRun を取得して start! し、サブクラスの run_batch を実行する。
# 途中で例外が上がったら fail! してから再 raise する。
# 各ジョブは run_batch(batch) の実装だけを書く。
module BatchJob
  extend ActiveSupport::Concern

  # 1件分の処理失敗を表す例外。collect_results の rescue 対象に含めて使う。
  class ItemFailure < StandardError; end

  def perform(batch_run_id)
    batch = BatchRun.find(batch_run_id)
    batch.start!
    run_batch(batch)
  rescue => e
    batch&.fail!(e)
    raise
  end

  private

  def run_batch(batch)
    raise NotImplementedError, "#{self.class} は run_batch を実装してください"
  end

  # 対象を1件ずつ処理し、details（label/ok/reason）と成功・失敗件数を集計する。
  # ブロックは成功時の reason（nil可）を返す。失敗は rescue_classes に含まれる
  # 例外を raise すると reason=例外メッセージとして記録され、処理を続ける。
  # rescue 対象外の例外はそのまま上がり、バッチ全体が失敗になる。
  # 戻り値: [details, success_count, failure_count]
  def collect_results(targets, rescue_classes: [], label:)
    details = []
    success = 0
    failure = 0
    targets.each do |target|
      begin
        reason = yield(target)
        details << { "label" => label.call(target), "ok" => true, "reason" => reason }
        success += 1
      rescue *rescue_classes => e
        details << { "label" => label.call(target), "ok" => false, "reason" => e.message }
        failure += 1
      end
    end
    [ details, success, failure ]
  end
end
