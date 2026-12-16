# frozen_string_literal: true

# 入庫予定の一覧（入庫予定日の早い順、遅延も含む）
class AiAssistant::Tools::InboundSchedules < AiAssistant::Tools::Base
  def self.definition
    {
      name: "inbound_schedules",
      description: "入庫予定の一覧（入庫予定日の早い順、遅延も含む）",
      parameters: {
        type: "OBJECT",
        properties: {
          status: { type: "STRING", description: status_description(InboundSchedule::STATUSES) }
        }
      }
    }
  end

  def call
    status = args["status"]
    if (error = invalid_status_error(status, InboundSchedule::STATUSES))
      return error
    end

    schedules = InboundSchedule.includes(:supplier, :warehouse, inbound_schedule_lines: { product_variant: :product })
                               .order(:scheduled_date, :id)
    schedules = schedules.where(status: status) if status.present?
    {
      inbound_schedules: schedules.limit(LIMIT).map do |schedule|
        {
          schedule_number: schedule.schedule_number,
          supplier_name: schedule.supplier.name,
          warehouse_code: schedule.warehouse.code,
          scheduled_date: schedule.scheduled_date.iso8601,
          status_label: schedule.status_label,
          overdue: schedule.overdue?,
          lines: schedule.inbound_schedule_lines.map do |line|
            { sku: line.product_variant.sku, quantity: line.quantity }
          end
        }
      end
    }
  end
end
