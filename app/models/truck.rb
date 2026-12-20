# frozen_string_literal: true

class Truck < ApplicationRecord
  include AuditLoggable

  belongs_to :warehouse
  has_many :shipment_boxes, dependent: :restrict_with_error
  has_many :mileage_entries, class_name: "TruckMileageEntry", dependent: :restrict_with_error
  has_many :vehicle_terminals, dependent: :restrict_with_error
  has_one_attached :photo, dependent: :purge_later

  STATUS_LABELS = {
    "active" => "稼働中",
    "maintenance" => "整備中",
    "idle" => "休車"
  }.freeze
  STATUS_OPTIONS = STATUS_LABELS.map { |value, label| { value: value, label: label } }.freeze
  PHOTO_CONTENT_TYPES = ProductVariant::IMAGE_CONTENT_TYPES
  PHOTO_MAX_BYTE_SIZE = ProductVariant::IMAGE_MAX_BYTE_SIZE
  FILTER_KEYS = %i[warehouse_id status].freeze

  validates :vehicle_number, presence: true, uniqueness: true
  validates :registration_number, :vehicle_type, :inspection_due_on, presence: true
  validates :capacity, numericality: { greater_than: 0 }
  validates :status, inclusion: { in: STATUS_LABELS.keys }
  validate :photo_format_and_size

  scope :ordered, -> { order(:vehicle_number) }

  def self.status_options
    STATUS_OPTIONS
  end

  def self.status_label_for(status)
    STATUS_LABELS[status]
  end

  def self.search(warehouse_id: nil, status: nil)
    scope = ordered.includes(:warehouse).with_attached_photo
    scope = scope.where(warehouse_id: warehouse_id) if warehouse_id.present?
    scope = scope.where(status: status) if STATUS_LABELS.key?(status)
    scope
  end

  def label
    "トラック #{vehicle_number}"
  end

  def status_label
    self.class.status_label_for(status)
  end

  def maximum_boxes_by_packaging_size
    Shipping::TruckLoadCalculator.call(
      capacity: capacity, packaging_sizes: ProductRegistry::PACKAGING_SIZES
    )
  end

  def maximum_box_count
    maximum_boxes_by_packaging_size.values.sum
  end

  def photo_path
    return unless photo.attached?

    Rails.application.routes.url_helpers.rails_blob_path(photo, only_path: true)
  end

  private

  def photo_format_and_size
    return unless photo.attached?

    unless PHOTO_CONTENT_TYPES.include?(photo.blob.content_type)
      errors.add(:photo, "は PNG / JPEG / GIF / WebP 形式の画像を指定してください")
    end
    return unless photo.blob.byte_size > PHOTO_MAX_BYTE_SIZE

    errors.add(:photo, "は #{PHOTO_MAX_BYTE_SIZE / 1.megabyte}MB 以下の画像を指定してください")
  end
end
