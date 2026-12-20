# frozen_string_literal: true

class TruckTracking::Distance
  EARTH_RADIUS_KM = 6371.0088

  def self.call(locations:)
    locations.each_cons(2).sum do |previous, current|
      distance_between(previous, current)
    end.round(3)
  end

  def self.distance_between(previous, current)
    latitude_delta = degrees_to_radians(current.fetch(:latitude) - previous.fetch(:latitude))
    longitude_delta = degrees_to_radians(current.fetch(:longitude) - previous.fetch(:longitude))
    latitude_one = degrees_to_radians(previous.fetch(:latitude))
    latitude_two = degrees_to_radians(current.fetch(:latitude))
    haversine = Math.sin(latitude_delta / 2)**2 +
                Math.cos(latitude_one) * Math.cos(latitude_two) *
                Math.sin(longitude_delta / 2)**2

    2 * EARTH_RADIUS_KM * Math.asin(Math.sqrt([ haversine, 1 ].min))
  end
  private_class_method :distance_between

  def self.degrees_to_radians(degrees)
    degrees * Math::PI / 180
  end
  private_class_method :degrees_to_radians
end
