# frozen_string_literal: true

# Webhook の購読先。業務イベントが発生したら、購読している有効な Webhook へ
# Webhooks::Dispatcher が配送（WebhookDelivery）を作り、非同期に POST する。
class Webhook < ApplicationRecord
  include AuditLoggable

  # URL はクエリ等に認証情報を含み得るため監査ログへ複製しない
  # （secret は名前による一律除外で既に対象外）
  audit_excluded_attributes %i[url]

  has_many :webhook_deliveries, dependent: :destroy

  validates :name, presence: true
  validates :url, presence: true,
            format: { with: %r{\Ahttps?://\S+\z}, message: "は http:// または https:// で始めてください" }
  validates :secret, presence: true
  validate :events_must_be_known
  # SSRF 対策: 内部アドレスを指す URL は登録できない（送信時にも再検査する）。
  # URL を変えない更新（有効/無効の切り替え等）では名前解決を繰り返さない。
  validate :url_must_not_point_to_private_address,
           if: -> { url.present? && (new_record? || will_save_change_to_url?) }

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

  def url_must_not_point_to_private_address
    reason = Webhooks::UrlGuard.new.registration_block_reason(url)
    errors.add(:url, reason) if reason
  end

  def events_must_be_known
    unknown = Array(events) - Webhooks::EventCatalog.names
    return if unknown.empty?

    errors.add(:events, "に不明なイベントが含まれています: #{unknown.join(', ')}")
  end
end
