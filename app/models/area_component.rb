# frozen_string_literal: true

class AreaComponent < ApplicationRecord
  include AuditLoggable

  belongs_to :area, inverse_of: :area_components

  before_validation :normalize_address_parts

  validates :prefecture, presence: true
  validates :prefecture, uniqueness: { scope: [ :area_id, :municipality ] }

  def label
    [ prefecture, municipality.presence ].compact.join
  end

  def matches_address?(address)
    normalized_address = normalize(address)
    return false unless normalized_address.include?(normalize(prefecture))
    return true if municipality.blank?

    normalized_address.include?(normalize(municipality))
  end

  private

  def normalize_address_parts
    self.prefecture = prefecture&.strip
    self.municipality = municipality&.strip.presence
  end

  def normalize(value)
    value.to_s.delete(" \t\r\n　")
  end
end
