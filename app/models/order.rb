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

  validates :order_number, presence: true, uniqueness: true
  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :recipient_name, presence: true
  validates :recipient_address, presence: true
  validates :delivery_date, presence: true
  validates :status, presence: true, inclusion: { in: STATUSES.keys }

  def status_label
    STATUSES[status]
  end

  def self.status_options
    STATUSES.map { |value, label| { value: value, label: label } }
  end
end
