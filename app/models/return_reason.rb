# frozen_string_literal: true

# 返品理由マスター。返品登録時に選択する（廃棄理由マスターと同じ作り）。
class ReturnReason < ApplicationRecord
  include LabeledOptions
  include CodeNameSearch
  include AuditLoggable

  has_many :shipment_returns, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_no_shipment_returns, prepend: true

  def label
    "#{code} #{name}"
  end

  scope :ordered, -> { order(:code) }

  private

  def ensure_no_shipment_returns
    return unless shipment_returns.exists?

    errors.add(:base, "返品履歴が存在する返品理由は削除できません")
    throw(:abort)
  end
end
