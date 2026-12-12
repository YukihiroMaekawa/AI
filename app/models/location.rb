# frozen_string_literal: true

class Location < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
  include AuditLoggable

  belongs_to :warehouse
  has_many :shelves, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: { scope: :warehouse_id }
  validates :name, presence: true

  # 出荷口からの近さを表す優先順位（小さいほど近い）。
  # 既定値はマイグレーションの100で、ABC分析の移動提案の判定に使う
  DEFAULT_PRIORITY = 100
  validates :priority, numericality: { only_integer: true, greater_than: 0 }

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_no_shelves, prepend: true

  def label
    "#{code} #{name}"
  end

  scope :ordered, -> { order(:code) }

  # 棚の件数を shelves_count として持つ一覧用クエリ
  def self.with_shelves_count
    left_joins(:shelves)
      .select("locations.*, COUNT(shelves.id) AS shelves_count")
      .group("locations.id")
  end

  private

  def ensure_no_shelves
    return unless shelves.exists?

    errors.add(:base, "棚が存在するロケーションは削除できません")
    throw(:abort)
  end
end
