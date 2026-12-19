# frozen_string_literal: true

module Areas
  class AddressMatcher
    def self.call(address:, areas: nil)
      return [] if address.blank?

      areas ||= Area.includes(:area_components).to_a
      matches = areas.flat_map do |area|
        area.area_components.filter_map do |component|
          [ area, component ] if component.matches_address?(address)
        end
      end
      specificity = matches.map { |_area, component| component.municipality.present? ? 1 : 0 }.max
      return [] unless specificity

      matches.filter_map do |area, component|
        area if (component.municipality.present? ? 1 : 0) == specificity
      end.uniq(&:id).sort_by(&:name)
    end
  end
end
