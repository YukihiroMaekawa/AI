# frozen_string_literal: true

# 倉庫マスター。在庫管理の最上位キー（倉庫 > ロケーション > 棚）。
class Warehouse < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
  has_many :locations, dependent: :restrict_with_error
  has_many :product_stocks, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_no_locations, prepend: true

  def label
    "#{code} #{name}"
  end

  scope :ordered, -> { order(:code) }

  private

  def ensure_no_locations
    return unless locations.exists?

    errors.add(:base, "ロケーションが存在する倉庫は削除できません")
    throw(:abort)
  end
end
