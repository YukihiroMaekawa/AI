# frozen_string_literal: true

# バッチジョブ共通の外枠。
# BatchRun を行ロックして queued のときだけ start! し、サブクラスの
# run_batch を実行する。処理中・完了・失敗のバッチを再実行しても
# 何もしない（ジョブの二重投入・再実行で処理が二重に走らない冪等性）。
# 途中で例外が上がったら fail! してから再 raise する。
# 各ジョブは run_batch(batch) の実装だけを書く。
module BatchJob
  extend ActiveSupport::Concern

  # 1件分の処理失敗を表す例外。collect_results の rescue 対象に含めて使う。
  class ItemFailure < StandardError; end

  # 監査ログの文脈（経路=バッチ）を張って実行する。
  # バッチ内のモデル変更は AuditLoggable がこの文脈で変更行として記録し、
  # 各行の details から BatchRun（バッチ管理画面の詳細）へ辿れる。
  # 状態遷移（処理中・完了・失敗）はバッチ管理画面へリアルタイム配信する。
  def perform(batch_run_id)
    batch = nil
    claimed = false
    AuditContext.set(channel: "batch", action: "execute",
                     details: { "batch_run_id" => batch_run_id }) do
      batch = BatchRun.find(batch_run_id)
      claimed = claim(batch)
      # queued 以外（処理中・完了・失敗）は再実行せず、そのまま戻る
      return unless claimed

      batch_run_broadcaster.call(batch)
      run_batch(batch)
      batch_run_broadcaster.call(batch.reload)
    end
  rescue => e
    # 開始を確保できていないバッチは、他の実行の結果を上書きしない
    if claimed && batch
      batch.fail!(e)
      batch_run_broadcaster.call(batch)
      record_audit_failure(batch, e)
    end
    raise
  end

  private

  # 行ロックして状態を再確認し、queued のときだけ処理中へ遷移させる。
  # 同じバッチのジョブが同時に走っても、開始できるのは1件だけ。
  # ロックは遷移の間だけ持ち、run_batch の実行中は保持しない
  def claim(batch)
    batch.with_lock do
      return false unless batch.status == "queued"

      batch.start!
      true
    end
  end

  # 配信者は差し替え可能にしておく（テストではダブルを注入できる）
  def batch_run_broadcaster
    @batch_run_broadcaster ||= BatchRunBroadcaster.new
  end

  # バッチ全体の失敗を監査ログにも残す（詳細は BatchRun 側の履歴へ辿る。
  # エラーメッセージは入力内容を含み得るため監査ログへは複製しない）
  def record_audit_failure(batch, error)
    return if batch.nil?

    AuditLog.record!(
      channel: "batch", feature: "batch_runs", action: "execute", result: "failure",
      subject: batch,
      details: { "batch_run_id" => batch.id, "error_class" => error.class.name }
    )
  rescue => audit_error
    Rails.logger.error("監査ログの記録に失敗しました: #{audit_error.class}: #{audit_error.message}")
  end

  def run_batch(batch)
    raise NotImplementedError, "#{self.class} は run_batch を実装してください"
  end

  # 対象を取った時点で正確な対象件数をバッチ履歴へ書き、画面へ配信する。
  # 対象件数は投入時点では正確ではないため、作成時には書かない
  def record_total_count(batch, count)
    batch.record_total_count!(count)
    batch_run_broadcaster.call(batch)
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

  # 対象スコープから外れた（実行前に状態が変わって処理対象から外れた）
  # レコードを失敗として details に追加し、その件数を返す。
  # 処理済みかどうかは collect_results が記録した label と突き合わせて判定する
  def record_out_of_scope(scope, details, label:, reason:)
    processed = details.map { |d| d["label"] }
    count = 0
    scope.find_each do |record|
      text = label.call(record)
      next if processed.include?(text)

      count += 1
      details << { "label" => text, "ok" => false, "reason" => reason }
    end
    count
  end
end
