# frozen_string_literal: true

# Webhook 配送1件の送信。ペイロードと署名ヘッダーを組み立てて
# HTTP クライアントへ渡し、[レスポンスコード, エラーメッセージ] を返す
# （成功時はエラー nil。2xx 以外と通信エラーは失敗として返す）。
# 試行履歴・再送・監査ログは WebhookDeliveryJob の責務。
#
# 署名はタイムスタンプ（Unix 秒）と本文を「<タイムスタンプ>.<本文>」の形で
# つないだ文字列への HMAC-SHA256。受信側はタイムスタンプの鮮度も確かめることで、
# 傍受したリクエストの再送（リプレイ）を拒否できる。
#
# HTTP クライアントと時計はコンストラクタで注入でき、テストでは
# instance_double や固定時刻に差し替えて組み立て内容だけを検証できる。
class Webhooks::Sender
  def initialize(http_client: Webhooks::HttpClient.new, clock: -> { Time.current })
    @http_client = http_client
    @clock = clock
  end

  def call(delivery)
    webhook = delivery.webhook
    body = delivery.payload.to_json
    timestamp = @clock.call.to_i
    headers = {
      "Content-Type" => "application/json",
      "X-Webhook-Event" => delivery.event,
      "X-Webhook-Delivery-Id" => delivery.id.to_s,
      "X-Webhook-Timestamp" => timestamp.to_s,
      "X-Webhook-Signature" =>
        "sha256=#{OpenSSL::HMAC.hexdigest('SHA256', webhook.secret, "#{timestamp}.#{body}")}"
    }
    response = @http_client.post(url: webhook.url, body: body, headers: headers)
    return [ response.code, nil ] if (200..299).cover?(response.code)

    [ response.code, "HTTP #{response.code}" ]
  rescue => e
    [ nil, "#{e.class}: #{e.message}" ]
  end
end
