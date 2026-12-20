# frozen_string_literal: true

class DriverWorkReportsController < ApplicationController
  def index
    report = Reports::DriverWorkReport.call(
      date: params[:date],
      period: params[:period],
      driver_id: params[:driver_id]
    )
    rows, pagination = paginate_array(report.fetch(:rows))
    render inertia: "driver_work_reports/index", props: {
      report: report.except(:rows),
      rows: rows,
      drivers: Driver.ordered.map { |driver|
        { id: driver.id, driver_code: driver.driver_code, name: driver.name }
      },
      pagination: pagination
    }
  end
end
