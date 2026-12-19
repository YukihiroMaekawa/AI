# frozen_string_literal: true

require "json"

class TruckTracking::CurrentLocations
  KEY_PREFIX = "truck_location"

  def self.call(truck_ids:, **options)
    new(**options).call(truck_ids: truck_ids)
  end

  def initialize(redis: nil, key_prefix: ENV.fetch("TRACK_LOCATION_REDIS_KEY_PREFIX", KEY_PREFIX))
    @redis = redis
    @key_prefix = key_prefix
  end

  def call(truck_ids:)
    return {} if ENV["TRACK_LOCATION_MOCK"] == "1"

    Array(truck_ids).compact.uniq.index_with { |truck_id| read_location(truck_id) }
  end

  private

  def read_location(truck_id)
    raw_location = redis.get("#{@key_prefix}:#{truck_id}")
    return if raw_location.blank?

    location = JSON.parse(raw_location)
    latitude = Float(location.fetch("latitude"))
    longitude = Float(location.fetch("longitude"))
    recorded_at = Time.zone.parse(location.fetch("recorded_at").to_s)
    return unless latitude.finite? && longitude.finite? && recorded_at
    return unless (-90..90).cover?(latitude) && (-180..180).cover?(longitude)

    { latitude: latitude, longitude: longitude, recorded_at: recorded_at.iso8601 }
  rescue Redis::BaseError, JSON::ParserError, KeyError, TypeError, ArgumentError
    nil
  end

  def redis
    @redis ||= Redis.new(url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0"))
  end
end
