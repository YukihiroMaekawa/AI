# frozen_string_literal: true

require "set"

class Reports::TruckFleetForecast
  HISTORY_DAYS = Reports::DemandForecast::HISTORY_DAYS
  LOAD_CAPACITY = Shipping::BoxCapacity::CAPACITY

  AreaRow = Struct.new(
    :area_id, :area_name, :warehouse_id, :warehouse_label, :forecast_orders,
    :boxes_by_size, :daily_load, :required_trucks, :active_trucks, :shortage, :surplus,
    keyword_init: true
  )
  WarehouseRow = Struct.new(
    :warehouse_id, :warehouse_label, :boxes_by_size, :daily_load, :required_trucks,
    :active_trucks, :shortage, :surplus, keyword_init: true
  )
  Transfer = Struct.new(
    :truck_id, :vehicle_number, :from_warehouse_id, :from_warehouse_label,
    :to_warehouse_id, :to_warehouse_label, keyword_init: true
  )
  Result = Struct.new(
    :period_days, :history_from, :history_to, :areas, :warehouses, :transfers,
    keyword_init: true
  )

  attr_reader :period_days, :history_from, :history_to

  def self.call(period_days: Reports::DemandForecast::DEFAULT_PERIOD_DAYS, today: Time.zone.today)
    new(period_days:, today:).call
  end

  def initialize(period_days: Reports::DemandForecast::DEFAULT_PERIOD_DAYS, today: Time.zone.today)
    @demand_forecast = Reports::DemandForecast.new(period_days:, today:)
    @period_days = @demand_forecast.period_days
    @history_from = @demand_forecast.history_from
    @history_to = @demand_forecast.history_to
  end

  def call
    forecast_rows = @demand_forecast.rows
    areas = Area.includes(:area_components, :warehouses).ordered.to_a
    warehouses = Warehouse.includes(:areas, :trucks).ordered.to_a
    trucks = warehouses.flat_map(&:trucks)
    sales_by_variant, order_counts = historical_distribution(areas)
    boxes_by_area = forecast_boxes(forecast_rows, sales_by_variant)
    area_rows = build_area_rows(areas, warehouses, trucks, boxes_by_area, order_counts)
    warehouse_rows = build_warehouse_rows(warehouses, trucks, area_rows)

    Result.new(
      period_days: period_days,
      history_from: history_from,
      history_to: history_to,
      areas: area_rows,
      warehouses: warehouse_rows,
      transfers: transfer_proposals(warehouse_rows, trucks, warehouses)
    )
  end

  private

  def historical_distribution(areas)
    sales_by_variant = Hash.new { |hash, variant_id| hash[variant_id] = Hash.new(0) }
    order_counts = Hash.new(0.0)
    counted_orders = Set.new
    warehouse_area_ids = areas.index_with { |area| area.warehouses.map(&:id).to_set }
    records = SalesRecord.where(kind: "sale", sale_date: history_from..history_to)
                         .where.not(order_id: nil, product_variant_id: nil)
                         .includes(:order)

    records.find_each do |record|
      order = record.order
      next unless order

      matching_areas = Areas::AddressMatcher.call(address: order.recipient_address, areas:)
      next if matching_areas.empty?

      share = 1.0 / matching_areas.size
      matching_areas.each do |area|
        warehouse_id = warehouse_area_ids.fetch(area).include?(order.warehouse_id) ?
                         order.warehouse_id : nil
        group = [ area.id, warehouse_id ]
        sales_by_variant[record.product_variant_id][group] += record.quantity * share
        order_key = [ order.id, group ]
        next unless counted_orders.add?(order_key)

        order_counts[group] += share
      end
    end
    [ sales_by_variant, order_counts ]
  end

  def forecast_boxes(forecast_rows, sales_by_variant)
    grouped_units = Hash.new { |hash, key| hash[key] = { units: 0.0, volume: 0.0 } }
    registries = ProductRegistry.where(product_variant_id: forecast_rows.map do |row|
      row.product_variant.id
    end).index_by(&:product_variant_id)
    forecast_rows.each do |row|
      next unless row.forecast_demand&.positive?

      registry = registries[row.product_variant.id]
      next unless registry

      sales_by_variant.fetch(row.product_variant.id, {}).each do |(area_id, warehouse_id), quantity|
        units = row.forecast_demand * quantity / row.sales_quantity
        next unless units.positive?

        key = [ area_id, warehouse_id, registry.packaging_size,
                registry.delivery_type, registry.hazardous ]
        grouped_units[key][:units] += units
        grouped_units[key][:volume] += units * Shipping::BoxCapacity.per_unit(registry.volume_rate)
      end
    end

    grouped_units.each_with_object(Hash.new { |hash, key| hash[key] = Hash.new(0) }) do |(key, totals), boxes|
      area_id, warehouse_id, packaging_size = key
      box_count = totals[:volume].positive? ? (totals[:volume] / LOAD_CAPACITY).ceil : 1
      boxes[[ area_id, warehouse_id ]][packaging_size] += box_count
    end
  end

  def build_area_rows(areas, warehouses, trucks, boxes_by_area, order_counts)
    warehouse_by_id = warehouses.index_by(&:id)
    active_counts = trucks.select { |truck| truck.status == "active" }.group_by(&:warehouse_id)
                          .transform_values(&:size)
    groups = boxes_by_area.keys | order_counts.keys
    areas.each do |area|
      groups << [ area.id, nil ] if area.warehouses.empty?
      area.warehouses.each { |warehouse| groups << [ area.id, warehouse.id ] }
    end

    groups.uniq.map do |area_id, warehouse_id|
      area = areas.find { |candidate| candidate.id == area_id }
      warehouse = warehouse_by_id[warehouse_id]
      boxes = boxes_by_area.fetch([ area_id, warehouse_id ], {}).sort.to_h
      required = required_trucks(boxes)
      active = active_counts.fetch(warehouse_id, 0)
      AreaRow.new(
        area_id: area.id,
        area_name: area.name,
        warehouse_id: warehouse_id,
        warehouse_label: warehouse&.label,
        forecast_orders: (order_counts[[ area_id, warehouse_id ]] * period_days / HISTORY_DAYS).round(1),
        boxes_by_size: boxes,
        daily_load: daily_load(boxes).round(2),
        required_trucks: required,
        active_trucks: active,
        shortage: required && [ required - active, 0 ].max,
        surplus: required && [ active - required, 0 ].max
      )
    end.sort_by { |row| [ row.area_name, row.warehouse_label.to_s ] }
  end

  def build_warehouse_rows(warehouses, trucks, area_rows)
    active_counts = trucks.select { |truck| truck.status == "active" }.group_by(&:warehouse_id)
                          .transform_values(&:size)
    area_rows_by_warehouse = area_rows.group_by(&:warehouse_id)
    warehouses.map do |warehouse|
      rows = area_rows_by_warehouse.fetch(warehouse.id, [])
      boxes = rows.each_with_object(Hash.new(0)) do |row, totals|
        row.boxes_by_size.each { |size, count| totals[size] += count }
      end.sort.to_h
      required = required_trucks(boxes)
      active = active_counts.fetch(warehouse.id, 0)
      WarehouseRow.new(
        warehouse_id: warehouse.id,
        warehouse_label: warehouse.label,
        boxes_by_size: boxes,
        daily_load: daily_load(boxes).round(2),
        required_trucks: required,
        active_trucks: active,
        shortage: required && [ required - active, 0 ].max,
        surplus: required && [ active - required, 0 ].max
      )
    end
  end

  def transfer_proposals(warehouse_rows, trucks, warehouses)
    remaining_shortages = warehouse_rows.to_h { |row| [ row.warehouse_id, row.shortage.to_i ] }
    available_sources = warehouse_rows.select { |row| row.surplus.to_i.positive? }
    warehouse_by_id = warehouses.index_by(&:id)
    proposals = []

    available_sources.each do |source|
      candidate_trucks = trucks.select do |truck|
        truck.warehouse_id == source.warehouse_id && truck.status == "active" &&
          transfer_available?(truck)
      end.sort_by(&:vehicle_number).first(source.surplus)
      candidate_trucks.each do |truck|
        target = warehouse_rows.find do |row|
          row.shortage.to_i.positive? && remaining_shortages[row.warehouse_id].positive? &&
            row.warehouse_id != source.warehouse_id &&
            warehouse_by_id.fetch(row.warehouse_id).areas.any?
        end
        break unless target

        proposals << Transfer.new(
          truck_id: truck.id,
          vehicle_number: truck.vehicle_number,
          from_warehouse_id: source.warehouse_id,
          from_warehouse_label: source.warehouse_label,
          to_warehouse_id: target.warehouse_id,
          to_warehouse_label: target.warehouse_label
        )
        remaining_shortages[target.warehouse_id] -= 1
      end
    end
    proposals
  end

  def transfer_available?(truck)
    !truck.shipment_boxes.where(status: "packed").exists? &&
      !truck.shipment_boxes.joins(:order).where(
        status: "shipped", orders: { delivery_date: Time.zone.today }
      ).exists?
  end

  def required_trucks(boxes_by_size)
    return unless @reference_capacity&.positive?

    (daily_load(boxes_by_size) / @reference_capacity).ceil
  end

  def daily_load(boxes_by_size)
    boxes_by_size.sum { |size, count| size.to_f * count } / period_days
  end

  def reference_capacity
    @reference_capacity ||= Truck.maximum(:capacity)&.to_f
  end
end
