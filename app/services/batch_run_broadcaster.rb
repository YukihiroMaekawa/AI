# frozen_string_literal: true

# BatchRun の状態をバッチ管理画面へリアルタイム配信する（Action Cable）。
# Redis は Pub/Sub の中継にだけ使い、永続データは持たない
# （正は BatchRun レコードで、画面は初期表示を DB から描く）。
# 配信に失敗してもバッチ処理自体は止めない（画面の手動更新で確認できる）。
# 配信先（Action Cable サーバー）はコンストラクタで注入でき、
# 呼び出し側（BatchStarter・BatchJob）はインスタンスを注入して使う
# （テストでは instance_double に差し替えられる）。
class BatchRunBroadcaster
  STREAM = "batch_runs"

  def self.broadcast(batch)
    new.broadcast(batch)
  end

  def initialize(cable: ActionCable.server)
    @cable = cable
  end

  def broadcast(batch)
    @cable.broadcast(STREAM, { batch: BatchRunSerializer.summary(batch, with_details: true) })
  rescue => e
    Rails.logger.error("バッチ進捗の配信に失敗しました: #{e.class}: #{e.message}")
  end
end
