# frozen_string_literal: true

# 欠品シミュレーションの自動実行の入口。GoodJob の cron で1日1回起動し
# （設定は config/application.rb の config.good_job.cron）、
# 手動実行と同じく BatchRun を作ってワーカへ渡す。
class ShortageSimulationScheduleJob < ApplicationJob
  queue_as :default

  def perform
    AuditContext.set(channel: "batch", feature: "shortage_simulations", action: "execute") do
      BatchStarter.start!(
        kind: "shortage_simulation",
        job: ShortageSimulationJob,
        total_count: Order.pending.count,
        input: { trigger: "auto" }
      )
    end
  end
end
