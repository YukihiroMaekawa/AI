# frozen_string_literal: true

# Webhook 配送ジョブ。配送レコード1件を送信し、試行履歴を残す。
# 失敗した場合は間隔を広げながら最大3回まで再送する（1分 → 5分 → 30分）。
# ApplicationJob の BatchJob 外枠（BatchRun 前提）は使わないため、
# perform を直接定義して差し替えている。
class WebhookDeliveryJob < ApplicationJob
  queue_as :default

  # 再送までの間隔（初回失敗後から順に使う）。試行回数の上限は 初回 + 再送3回。
  RETRY_DELAYS = [ 1.minute, 5.minutes, 30.minutes ].freeze
  MAX_ATTEMPTS = RETRY_DELAYS.size + 1

  def perform(delivery_id)
    delivery = WebhookDelivery.find_by(id: delivery_id)
    return if delivery.nil? || delivery.succeeded? || delivery.failed?

    attempt_number = delivery.attempts_count + 1
    response_code, error_message = send_webhook(delivery)
    succeeded = error_message.nil?

    record_attempt!(delivery, attempt_number, response_code, error_message, succeeded)
    record_audit_log(delivery, attempt_number, response_code, error_message, succeeded)
    handle_result(delivery, attempt_number, succeeded)
  end

  private

  # 送信試行を監査ログにも残す（経路=Webhook）。
  # 試行の詳細（レスポンス等）は WebhookDeliveryAttempt 側が正で、
  # 監査ログは「いつ・何を送り・結果はどうだったか」の索引として details に
  # 配送IDを持たせ、既存の送信履歴へ辿れるようにする。
  def record_audit_log(delivery, attempt_number, response_code, error_message, succeeded)
    AuditLog.record!(
      channel: "webhook", feature: "webhooks", action: "deliver",
      result: succeeded ? "success" : "failure",
      subject: delivery,
      subject_label: "Webhook #{delivery.webhook.name}（#{delivery.event}）",
      details: {
        "webhook_delivery_id" => delivery.id,
        "event" => delivery.event,
        "attempt_number" => attempt_number,
        "response_code" => response_code,
        "error" => error_message
      }
    )
  rescue => e
    Rails.logger.error("監査ログの記録に失敗しました: #{e.class}: #{e.message}")
  end

  # 試行履歴を1件追加し、配送レコード側の最新試行情報を更新する。
  # 2つの書き込みを1トランザクションにし、途中で落ちて試行回数だけが
  # ずれる（次回が同じ試行番号で一意制約違反になる）状態を防ぐ
  def record_attempt!(delivery, attempt_number, response_code, error_message, succeeded)
    delivery.transaction do
      delivery.webhook_delivery_attempts.create!(
        attempt_number: attempt_number,
        response_code: response_code,
        error_message: error_message,
        succeeded: succeeded
      )
      delivery.update!(
        attempts_count: attempt_number,
        last_response_code: response_code,
        last_error: error_message,
        last_attempted_at: Time.current
      )
    end
  end

  # 成功したら完了にし、失敗したら再送を予約するか上限到達で失敗にする
  def handle_result(delivery, attempt_number, succeeded)
    if succeeded
      delivery.update!(status: "succeeded", delivered_at: Time.current)
    elsif attempt_number < MAX_ATTEMPTS
      self.class.set(wait: RETRY_DELAYS[attempt_number - 1]).perform_later(delivery.id)
    else
      delivery.update!(status: "failed")
    end
  end

  # 送信して [レスポンスコード, エラーメッセージ] を返す。成功時はエラー nil。
  def send_webhook(delivery)
    webhook = delivery.webhook
    body = delivery.payload.to_json
    headers = {
      "Content-Type" => "application/json",
      "X-Webhook-Event" => delivery.event,
      "X-Webhook-Delivery-Id" => delivery.id.to_s,
      "X-Webhook-Signature" => "sha256=#{OpenSSL::HMAC.hexdigest('SHA256', webhook.secret, body)}"
    }
    response = WebhookHttpClient.post(url: webhook.url, body: body, headers: headers)
    return [ response.code, nil ] if (200..299).cover?(response.code)

    [ response.code, "HTTP #{response.code}" ]
  rescue => e
    [ nil, "#{e.class}: #{e.message}" ]
  end
end
