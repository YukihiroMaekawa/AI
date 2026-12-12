# frozen_string_literal: true

# WebhookDeliveryJob の送信先HTTPを差し替える共通ヘルパー。
# 外部境界である WebhookHttpClient.post だけを RSpec のスタブで置き換え、
# ジョブ本体は実物を実行する。戻り値は送信引数（呼ばれなければ nil）。
module WebhookHttpStub
  def perform_with_stubbed_http(response: nil, error: nil)
    captured = nil
    allow(WebhookHttpClient).to receive(:post) do |url:, body:, headers:|
      captured = { url: url, body: body, headers: headers }
      raise error if error

      response
    end
    WebhookDeliveryJob.perform_now(@delivery.id)
    captured
  end
end
