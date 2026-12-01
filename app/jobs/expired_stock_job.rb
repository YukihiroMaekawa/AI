# frozen_string_literal: true

# 期限切れ数の再計算ジョブ。GoodJob の cron で1日1回起動する
# （設定は config/application.rb の config.good_job.cron）。
class ExpiredStockJob < ApplicationJob
  queue_as :default

  def perform
    ExpiredStockRefresher.refresh!
  end
end
