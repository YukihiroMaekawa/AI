# frozen_string_literal: true

class Product < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
  has_many :stocks, dependent: :restrict_with_error
  has_many :order_lines, dependent: :restrict_with_error
  has_many :inbound_schedule_lines, dependent: :restrict_with_error
  has_many :product_stocks, dependent: :destroy

  PACKING_TYPES = {
    "small" => "小箱",
    "medium" => "中箱",
    "large" => "大箱",
    "fragile" => "壊れ物（専用梱包）"
  }.freeze

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
  validates :category, presence: true
  validates :weight_grams, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :packing_type, presence: true, inclusion: { in: PACKING_TYPES.keys }
  # 容積率の上限は箱の容量（BoxCapacity::CAPACITY）と一致する
  validates :volume_rate, numericality: { only_integer: true,
                                            greater_than_or_equal_to: 1,
                                            less_than_or_equal_to: BoxCapacity::CAPACITY },
            allow_nil: true

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_not_referenced, prepend: true

  def packing_label
    PACKING_TYPES[packing_type]
  end

  # 1箱に入る個数（容積率から導出。例: 容積率20 → 5個）。未設定なら nil
  # 計算ルールは BoxCapacity に一元化されている
  def units_per_box
    BoxCapacity.units_per_box(volume_rate)
  end

  # この商品の配送種別（箱割りで伝票を分ける単位）。
  # ShipmentBox::DELIVERY_TYPES のキーに対応する。両フラグが付く商品はない前提
  def delivery_type
    return "mail" if mail_delivery
    return "cool" if cool_delivery

    "normal"
  end

  def label
    "#{code} #{name}"
  end

  def self.packing_type_options
    hash_options(PACKING_TYPES)
  end

  scope :ordered, -> { order(:code) }

  # 商品マスター一覧の検索（部分一致、いずれも任意）
  def self.search(code: nil, name: nil, category: nil)
    scope = ordered
    scope = scope.where("code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope = scope.where("category ILIKE ?", "%#{category}%") if category.present?
    scope
  end

  private

  def ensure_not_referenced
    if stocks.exists? || order_lines.exists?
      errors.add(:base, "注文または在庫が存在する商品は削除できません")
    end
    errors.add(:base, "入庫予定が存在する商品は削除できません") if inbound_schedule_lines.exists?
    throw(:abort) if errors[:base].any?
  end
end
