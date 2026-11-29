# frozen_string_literal: true

class Order < ApplicationRecord
  belongs_to :product
  has_many :allocations, dependent: :destroy

  STATUSES = {
    "pending" => "未出荷",
    "allocated" => "引当済",
    "shipped" => "出荷済",
    "cancelled" => "キャンセル"
  }.freeze

  CARRIERS = {
    "yamato" => "ヤマト運輸",
    "sagawa" => "佐川急便",
    "japan_post" => "日本郵便",
    "seino" => "西濃運輸"
  }.freeze

  validates :order_number, presence: true, uniqueness: true
  validates :carrier, inclusion: { in: CARRIERS.keys }, allow_blank: true
  validates :slip_number, uniqueness: true, allow_nil: true
  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :recipient_name, presence: true
  validates :recipient_address, presence: true
  validates :delivery_date, presence: true
  validates :status, presence: true, inclusion: { in: STATUSES.keys }

  def status_label
    STATUSES[status]
  end

  def carrier_label
    CARRIERS[carrier.presence || "yamato"]
  end

  def self.carrier_options
    CARRIERS.map { |value, label| { value: value, label: label } }
  end

  def generate_slip_number!
    return if slip_number.present?
    update!(slip_number: "DSP-#{Time.zone.today.strftime('%Y%m%d')}-#{format('%06d', id % 1_000_000)}")
  end

  def self.status_options
    STATUSES.map { |value, label| { value: value, label: label } }
  end

  scope :in_status, ->(status) { where(status: status) }

  # 注文一覧の絞り込み（いずれも任意、部分一致は ILIKE）
  def self.filtered(order_number: nil, product_id: nil, recipient_name: nil,
                    status: nil, delivery_from: nil, delivery_to: nil)
    scope = includes(:product)
    scope = scope.where("order_number ILIKE ?", "%#{order_number}%") if order_number.present?
    scope = scope.where(product_id: product_id) if product_id.present?
    scope = scope.where("recipient_name ILIKE ?", "%#{recipient_name}%") if recipient_name.present?
    scope = scope.where(status: status) if status.present?
    scope = scope.where(delivery_date: delivery_from..) if delivery_from.present?
    scope = scope.where(delivery_date: ..delivery_to) if delivery_to.present?
    scope
  end
end
