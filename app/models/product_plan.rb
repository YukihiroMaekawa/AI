# frozen_string_literal: true

# 商品企画（例: 2026春物）。販売期間を持ち、期間外の企画に属する商品は
# 注文登録できない。期間の開始・終了は片方だけの設定も許し、
# 両方未設定なら常時販売可。
class ProductPlan < ApplicationRecord
  include LabeledOptions
  include AuditLoggable

  has_many :products, dependent: :restrict_with_error
  has_many :packing_insert_settings, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
  validate :sales_period_valid

  scope :ordered, -> { order(:code) }

  FILTER_KEYS = %i[code name].freeze

  def self.search(code: nil, name: nil)
    scope = ordered
    scope = scope.where("code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  # 指定日に販売できるか（期間の境界日を含む）
  def sellable_on?(date = Date.current)
    return false if sales_start_on && date < sales_start_on
    return false if sales_end_on && date > sales_end_on

    true
  end

  def label
    "#{code} #{name}"
  end

  # 画面表示用の販売期間ラベル（組み立てはサーバー側）
  def sales_period_label
    return "常時" if sales_start_on.nil? && sales_end_on.nil?

    "#{sales_start_on || '開始日なし'} 〜 #{sales_end_on || '終了日なし'}"
  end

  private

  def sales_period_valid
    return if sales_start_on.nil? || sales_end_on.nil?
    return if sales_end_on >= sales_start_on

    errors.add(:sales_end_on, "は販売開始日以降の日付を指定してください")
  end
end
