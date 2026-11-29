# frozen_string_literal: true

# 箱割りの結果できる「箱」= 伝票1枚に対応する配送単位。
# 1注文が配送種別（通常／メール便／クール便）と容積率の都合で複数箱に分かれる。
class ShipmentBox < ApplicationRecord
  belongs_to :order
  belongs_to :packing_run
  has_many :items, class_name: "ShipmentBoxItem", dependent: :destroy, inverse_of: :shipment_box
  has_many :allocations, through: :items

  DELIVERY_TYPES = {
    "normal" => "通常",
    "mail" => "メール便",
    "cool" => "クール便"
  }.freeze

  STATUSES = {
    "packed" => "箱割り済",
    "shipped" => "出庫済"
  }.freeze

  validates :sequence, presence: true
  validates :delivery_type, presence: true, inclusion: { in: DELIVERY_TYPES.keys }
  validates :slip_number, presence: true, uniqueness: true
  validates :status, presence: true, inclusion: { in: STATUSES.keys }

  def delivery_type_label
    DELIVERY_TYPES[delivery_type]
  end

  def status_label
    STATUSES[status]
  end

  def shipped?
    status == "shipped"
  end

  # この箱の全引当が検品済みか（出庫の前提条件）
  def all_inspected?
    allocations.all? { |alloc| alloc.inspected_at.present? }
  end

  scope :ordered, -> { order(:sequence) }
end
