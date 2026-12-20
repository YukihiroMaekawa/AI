# frozen_string_literal: true

require "json"

class TruckTracking::LocationUpdate
  KEY_PREFIX = "truck_location"

  def self.call(truck:, latitude:, longitude:, **options)
    new(**options).call(truck: truck, latitude: latitude, longitude: longitude)
  end

  def initialize(redis: nil, broadcaster: TruckTracking::LocationBroadcaster,
                 key_prefix: ENV.fetch("TRACK_LOCATION_REDIS_KEY_PREFIX", KEY_PREFIX))
    @redis = redis
    @broadcaster = broadcaster
    @key_prefix = key_prefix
  end

  def call(truck:, latitude:, longitude:)
    location = {
      latitude: coordinate(latitude, -90..90),
      longitude: coordinate(longitude, -180..180),
      recorded_at: Time.current.iso8601
    }
    redis.set("#{@key_prefix}:#{truck.id}", JSON.generate(location))
    @broadcaster.call(truck.id)
    location
  end

  private

  def coordinate(value, range)
    number = Float(value)
    raise ArgumentError unless number.finite? && range.cover?(number)

    number
  rescue TypeError, ArgumentError
    raise ArgumentError, "Invalid location coordinate"
  end

  def redis
    @redis ||= Redis.new(url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0"))
  end
end
