# frozen_string_literal: true

# 仕入先マスター。入庫予定が仕入先コード（CD）で参照する。
class Supplier < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
  include AuditLoggable
  has_many :inbound_schedules, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_no_inbound_schedules, prepend: true

  def label
    "#{code} #{name}"
  end

  scope :ordered, -> { order(:code) }

  # 仕入先マスター一覧の検索（部分一致、いずれも任意）
  def self.search(code: nil, name: nil)
    scope = ordered
    scope = scope.where("code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  private

  def ensure_no_inbound_schedules
    return unless inbound_schedules.exists?

    errors.add(:base, "入庫予定が存在する仕入先は削除できません")
    throw(:abort)
  end
end
