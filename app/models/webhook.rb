# frozen_string_literal: true

# Webhook の購読先。業務イベントが発生したら、購読している有効な Webhook へ
# WebhookDispatcher が配送（WebhookDelivery）を作り、非同期に POST する。
class Webhook < ApplicationRecord
  include AuditLoggable
  has_many :webhook_deliveries, dependent: :destroy

  validates :name, presence: true
  validates :url, presence: true,
            format: { with: %r{\Ahttps?://\S+\z}, message: "は http:// または https:// で始めてください" }
  validates :secret, presence: true
  validate :events_must_be_known

  before_validation :generate_secret, on: :create

  scope :enabled, -> { where(enabled: true) }
  # jsonb の包含クエリで、指定イベントを購読している Webhook を引く
  scope :subscribed_to, ->(event) { where("events @> ?", [ event ].to_json) }

  def self.generate_secret
    SecureRandom.hex(32)
  end

  def subscribed_to?(event)
    events.include?(event)
  end

  # シークレットを再発行する（古いシークレットでの署名検証はできなくなる）
  def regenerate_secret!
    update!(secret: self.class.generate_secret)
  end

  private

  def generate_secret
    self.secret ||= self.class.generate_secret
  end

  def events_must_be_known
    unknown = Array(events) - WebhookEventCatalog.names
    return if unknown.empty?

    errors.add(:events, "に不明なイベントが含まれています: #{unknown.join(', ')}")
  end
end
