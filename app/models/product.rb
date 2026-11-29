# frozen_string_literal: true

class Product < ApplicationRecord
  has_many :stocks, dependent: :restrict_with_error
  has_many :order_lines, dependent: :restrict_with_error
  has_one :product_stock, dependent: :destroy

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
  validates :volume_rate, numericality: { only_integer: true,
                                            greater_than_or_equal_to: 1,
                                            less_than_or_equal_to: 100 },
            allow_nil: true

  def packing_label
    PACKING_TYPES[packing_type]
  end

  # 1箱に入る個数（容積率から導出。例: 容積率20 → 5個）。未設定なら nil
  def units_per_box
    return nil if volume_rate.blank?

    100 / volume_rate
  end

  # その個数を詰めるのに必要な箱数（切り上げ）。容積率が未設定なら nil
  def boxes_required(quantity)
    return nil if volume_rate.blank?

    (quantity * volume_rate / 100.0).ceil
  end

  def label
    "#{code} #{name}"
  end

  def self.packing_type_options
    PACKING_TYPES.map { |value, label| { value: value, label: label } }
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

  # 選択肢リスト用（注文・在庫フォームの商品セレクト）
  def self.labeled_options
    ordered.map { |product| { id: product.id, label: product.label } }
  end
end
