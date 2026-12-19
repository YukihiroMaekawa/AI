# frozen_string_literal: true

class TruckTracking::Dashboard
  STATUS = {
    running: { label: "運行中", color: "green" },
    stopped: { label: "停止中", color: "yellow" },
    logged_out: { label: "未ログイン", color: "gray" }
  }.freeze

  def self.call(**options)
    new(**options).call
  end

  def initialize(current_locations: TruckTracking::CurrentLocations)
    @current_locations = current_locations
  end

  def call
    trucks = Truck.includes(:warehouse, :vehicle_terminals).ordered.to_a
    terminal_ids = trucks.flat_map { |truck| truck.vehicle_terminals.map(&:id) }
    sessions = DriverSession.where(vehicle_terminal_id: terminal_ids, expires_at: Time.current..)
                            .includes(:driver).order(created_at: :desc).group_by(&:vehicle_terminal_id)
    locations = @current_locations.call(truck_ids: trucks.map(&:id))

    trucks.map do |truck|
      terminal = truck.vehicle_terminals.min_by(&:id)
      session = sessions.dig(terminal&.id)&.max_by(&:created_at)
      status = status_for(session)
      location = locations[truck.id] || {}

      {
        id: truck.id,
        vehicle_number: truck.vehicle_number,
        driver_name: session&.driver&.name,
        warehouse_label: truck.warehouse.label,
        vehicle_terminal_id: terminal&.id,
        status: status[:label],
        status_color: status[:color],
        latitude: location[:latitude],
        longitude: location[:longitude],
        last_updated_at: location[:recorded_at]
      }
    end
  end

  private

  def status_for(session)
    return STATUS[:logged_out] unless session
    return STATUS[:stopped] if session.stopped?

    STATUS[:running]
  end
end
