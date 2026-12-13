# frozen_string_literal: true

# WebhookDeliveryJob の送信（Webhooks::Sender）を差し替える共通ヘルパー。
# 送信の組み立て（署名ヘッダー等）は webhook_sender_spec が検証し、
# ジョブのテストは送信結果 [レスポンスコード, エラーメッセージ] だけを
# スタブして、試行履歴・再送・状態遷移を検証する。
# 戻り値は送信ダブル（呼ばれたかどうかを have_received で確認できる）。
module WebhookHttpStub
  def perform_with_stubbed_sender(result: [ 200, nil ])
    sender = instance_double(Webhooks::Sender)
    allow(sender).to receive(:call).and_return(result)
    allow(Webhooks::Sender).to receive(:new).and_return(sender)
    WebhookDeliveryJob.perform_now(@delivery.id)
    sender
  end
end
