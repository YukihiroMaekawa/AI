# frozen_string_literal: true

# 箱割りの結果できる「箱」= 伝票1枚に対応する配送単位。
# 1注文が配送種別（通常／メール便／クール便）と容積率の都合で複数箱に分かれる。
class ShipmentBox < ApplicationRecord
  include AuditLoggable
  belongs_to :order
  belongs_to :packing_run
  has_many :items, class_name: "ShipmentBoxItem", dependent: :destroy, inverse_of: :shipment_box
  has_many :allocations, through: :items
  # 返品の記録（1箱につき1件まで。登録・取消で箱と注文のステータスが連動する）
  has_one :shipment_return, dependent: :destroy

  DELIVERY_TYPES = {
    "normal" => "通常",
    "mail" => "メール便",
    "cool" => "クール便"
  }.freeze

  STATUSES = {
    "packed" => "箱割り済",
    "shipped" => "出庫済",
    "returned" => "返品済"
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

  def returned?
    status == "returned"
  end

  # 箱に入っている明細の合計個数
  def total_quantity
    items.sum(&:quantity)
  end

  # 検品済みの引当の件数
  def inspected_allocations_count
    allocations.count(&:inspected?)
  end

  # 出庫可能か（箱割り済で、引当があり、その全てが検品済みのときだけ true。
  # 出庫済・返品済の箱は検品済みでも出庫対象にしない）
  def ready_to_ship?
    status == "packed" && allocations.size.positive? &&
      inspected_allocations_count == allocations.size
  end

  scope :ordered, -> { order(:sequence) }
end
