require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Ai
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # 業務日付（期限切れ・遅延判定、伝票採番日、定期実行の時刻）はすべて
    # 日本時間で判定する。DB の保存は UTC のまま
    # （config.active_record.default_timezone は既定の :utc を変えない）
    config.time_zone = "Tokyo"

    # バッチ処理のワーカー（GoodJob / PostgreSQL）。実行は bin/jobs プロセスが担う
    config.active_job.queue_adapter = :good_job

    # 定期実行（GoodJob cron）。Webhook のアウトボックス処理を毎分、孤児blob掃除を午前1時、ポイント失効を午前2時、
    # 期限切れ数の再計算を午前3時、欠品シミュレーションをその後（午前4時）に行う
    # （期限切れ数を最新化してから判定するため）。
    # ポイント失効前通知は顧客向けメールのため午前9時に行う
    config.good_job.enable_cron = true
    config.good_job.cron = {
      webhook_delivery_poller: {
        cron: "* * * * *",
        class: "WebhookDeliveryPollerJob",
        description: "送信期限を過ぎたWebhook配送を送信する"
      },
      orphan_blob_cleanup: {
        cron: "0 1 * * *",
        class: "OrphanBlobCleanupJob",
        description: "未紐付けの商品画像ファイル（孤児blob）を削除する"
      },
      point_expiry: {
        cron: "0 2 * * *",
        class: "PointExpiryJob",
        description: "有効期限を過ぎたポイントを失効させる"
      },
      expired_stock: {
        cron: "0 3 * * *",
        class: "ExpiredStockJob",
        description: "賞味期限を過ぎたロットの期限切れ数を再計算する"
      },
      shortage_simulation: {
        cron: "0 4 * * *",
        class: "ShortageSimulationScheduleJob",
        description: "未引当注文が在庫と入庫予定で賄えるかを判定する"
      },
      point_expiry_notice: {
        cron: "0 9 * * *",
        class: "PointExpiryNoticeJob",
        description: "有効期限の30日前・7日前のポイントを顧客へメールで知らせる"
      },
      card_payment_charge: {
        cron: "0 * * * *",
        class: "CardPaymentScheduleJob",
        description: "全て出庫されたクレジットカード注文を登録済みカードで決済する"
      },
      payment_import: {
        cron: "0 * * * *",
        class: "PaymentImportScheduleJob",
        description: "GCSの入金CSVを取り込む"
      },
      ticket_lottery: {
        cron: "0 * * * *",
        class: "TicketLotteryScheduleJob",
        description: "抽選実行・当選申込の入金期限管理を行う"
      },
      ai_weekly_report: {
        cron: "0 8 * * 1",
        class: "AiWeeklyReportJob",
        description: "前週の売上・在庫・問い合わせを集計し、AI定期レポートを生成する"
      },
      ai_agent_monitor: {
        cron: "0 5 * * *",
        class: "AiAgentMonitorJob",
        description: "AIエージェントが欠品・配送遅延・問い合わせを点検する"
      }
    }

    # キャッシュ用 Redis の接続先。Cable・APIレート制限（DB 0）と混ざらないよう、
    # REDIS_URL の DB 番号を 1 に替えたものをキャッシュ専用にする
    redis_url = ENV.fetch("REDIS_URL", "redis://localhost:6379/0").sub(%r{/\z}, "")
    config.x.cache_redis_url =
      if redis_url.match?(%r{/\d+\z})
        redis_url.sub(%r{/\d+\z}, "/1")
      else
        "#{redis_url}/1"
      end

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
  end
end
