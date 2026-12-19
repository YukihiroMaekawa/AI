# frozen_string_literal: true

# Webhook 送信履歴（配送）の手動再送。
# 自動リトライを使い切った失敗配送を、管理画面から改めて送り直す。
class WebhookDeliveriesController < ApplicationController
  # POST /webhooks/:webhook_id/deliveries/:id/resend
  def resend
    webhook = Webhook.find(params[:webhook_id])
    delivery = webhook.webhook_deliveries.find(params[:id])
    unless delivery.resendable?
      return redirect_to webhook_path(webhook),
                         inertia: { errors: { base: "失敗した送信のみ再送できます" } }
    end

    resent = delivery.resend!
    record_resend_audit_log(webhook, delivery, resent)
    redirect_to webhook_path(webhook)
  end

  private

  # 再送の監査ログ。配送レコードは AuditLoggable ではないため
  # （全配送の作成・試行更新まで記録すると送信履歴と二重になる）、
  # 手動再送の操作だけをここで明示的に残す。
  # count_change! でリクエスト行（失敗判定）の二重記録を防ぐ
  def record_resend_audit_log(webhook, delivery, resent)
    AuditLog.record!(
      channel: AuditContext.channel, feature: "webhooks", action: "resend",
      result: "success",
      subject: resent,
      subject_label: "Webhook #{webhook.name}（#{delivery.event}）",
      ip_address: AuditContext.ip_address,
      http_method: AuditContext.http_method, path: AuditContext.path,
      details: {
        "webhook_delivery_id" => delivery.id,
        "resent_delivery_id" => resent.id,
        "event" => delivery.event
      }
    )
    AuditContext.count_change!
  rescue => e
    Rails.logger.error("監査ログの記録に失敗しました: #{e.class}: #{e.message}")
  end
end
