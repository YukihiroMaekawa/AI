# frozen_string_literal: true

class ApplicationChoice < ApplicationRecord
  include AuditLoggable

  belongs_to :ticket_application
  belongs_to :performance
  belongs_to :product_variant

  validates :priority, numericality: { only_integer: true, greater_than: 0 }
  validates :tax_rate, inclusion: { in: [ 8, 10 ] }
  validates :result, inclusion: { in: %w[pending won lost] }
  validates :performance_id, uniqueness: { scope: :ticket_application_id }
  validate :performance_and_variant_match_application
  validate :seat_type_matches_performance
  before_validation :snapshot_tax_rate, on: :create

  private

  def snapshot_tax_rate
    self.tax_rate = product_variant.tax_rate if product_variant
  end

  def performance_and_variant_match_application
    return if ticket_application.nil? || performance.nil? || product_variant.nil?

    unless performance.tour_id == ticket_application.sales_unit.tour_id
      errors.add(:performance, "は販売単位と同じツアーの公演を選択してください")
    end

    product = product_variant.product
    unless product&.venue_id == performance.venue_id &&
           product.product_plan&.sales_unit_id == ticket_application.sales_unit_id &&
           product_variant.ticket_product?
      errors.add(:product_variant, "は選択した公演・販売単位のチケット商品を選択してください")
    end
  end

  def seat_type_matches_performance
    return if seat_type.blank?
    return if ticket_application&.sales_unit&.seat_type_selection_enabled &&
              performance&.venue&.seats&.where(seat_type: seat_type)&.exists?

    errors.add(:seat_type, "は申込可能な座席種別を選択してください")
  end
end
