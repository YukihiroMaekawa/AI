# frozen_string_literal: true

# バッチ管理画面向けのリアルタイム配信チャネル。
# BatchRun の状態遷移は BatchRunBroadcaster が "batch_runs" ストリームへ
# 流し、購読側（バッチ一覧・詳細画面）は受け取った内容で表示を更新する。
# バッチ管理画面の権限が無いユーザーには購読させない。
class BatchRunsChannel < ApplicationCable::Channel
  def subscribed
    return reject unless current_user&.can_access?("batch_runs")

    stream_from BatchRunBroadcaster::STREAM
  end
end
