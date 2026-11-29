# frozen_string_literal: true

class Order < ApplicationRecord
  # 引当時に決まる出荷元倉庫（未引当は nil）。1注文の引当は単一倉庫内のみ
  belongs_to :warehouse, optional: true
  has_many :order_lines, -> { order(:id) }, dependent: :destroy, inverse_of: :order
  has_many :allocations, through: :order_lines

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
  validate :must_have_lines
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

  # 注文明細の合計個数
  def total_quantity
    order_lines.sum(&:quantity)
  end

  # 一覧表示用の商品サマリー（先頭明細のラベル＋他N件）
  def product_summary_label
    lines = order_lines
    return "" if lines.empty?
    "#{lines.first.product.label}#{lines.size > 1 ? " 他#{lines.size - 1}件" : ''}"
  end

  # 注文一覧の絞り込み（いずれも任意、部分一致は ILIKE）
  def self.filtered(order_number: nil, product_id: nil, recipient_name: nil,
                    status: nil, delivery_from: nil, delivery_to: nil)
    scope = includes(order_lines: :product)
    scope = scope.where("orders.order_number ILIKE ?", "%#{order_number}%") if order_number.present?
    if product_id.present?
      scope = scope.joins(:order_lines).where(order_lines: { product_id: product_id }).distinct
    end
    scope = scope.where("orders.recipient_name ILIKE ?", "%#{recipient_name}%") if recipient_name.present?
    scope = scope.where(status: status) if status.present?
    scope = scope.where(delivery_date: delivery_from..) if delivery_from.present?
    scope = scope.where(delivery_date: ..delivery_to) if delivery_to.present?
    scope
  end

  private

  def must_have_lines
    errors.add(:order_lines, "を1件以上入力してください") if order_lines.empty?
  end
end
