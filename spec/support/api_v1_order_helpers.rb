# frozen_string_literal: true

# 注文API（/api/v1/orders）リクエストスペックの共通準備。
# 登録・更新の両ファイルで使う注文番号・許可キー・正常系ペイロードを持つ。
# 利用側は ApiKeyAuth も include すること。
module ApiV1OrderHelpers
  NEW_ORDER_NUMBER = "API-2026-001"

  # 2番目の登録キーでも認証できることを検証するため、許可キーは2つ登録する
  def api_keys
    "#{ApiKeyAuth::API_KEY}, second-key"
  end

  def valid_payload(overrides = {})
    {
      order_number: NEW_ORDER_NUMBER,
      customer_code: "CUS-001",
      used_points: 0,
      recipient_name: "連携太郎",
      recipient_address: "東京都千代田区9-9-9",
      recipient_phone: "03-0000-0000",
      delivery_date: "2026-12-25",
      payment_method: "credit_card",
      lines: [ { sales_code: "SKU-001", quantity: 2 } ]
    }.merge(overrides)
  end
end
