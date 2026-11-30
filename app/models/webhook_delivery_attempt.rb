# frozen_string_literal: true

# Webhook 配送の試行1回分。成功・失敗どちらの場合も残し、
# レスポンスコードやエラー内容を管理画面の履歴で確認できるようにする。
class WebhookDeliveryAttempt < ApplicationRecord
  belongs_to :webhook_delivery

  validates :attempt_number, presence: true,
            numericality: { only_integer: true, greater_than: 0 },
            uniqueness: { scope: :webhook_delivery_id }
end
