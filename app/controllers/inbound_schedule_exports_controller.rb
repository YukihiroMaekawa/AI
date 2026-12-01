# frozen_string_literal: true

# 入庫予定CSVエクスポートの入口。絞り込み条件は入庫予定一覧と同一にする。
class InboundScheduleExportsController < ApplicationController
  include CsvExport

  self.csv_exporter_class = InboundScheduleCsvExporter
  self.csv_export_filename_prefix = "inbound_schedules"

  private

  def csv_export_scope
    InboundSchedule.filtered(**filter_params).order(:scheduled_date, :schedule_number)
  end

  def filter_params
    {
      schedule_number: params[:schedule_number] || "",
      supplier_id: params[:supplier_id] || "",
      warehouse_id: params[:warehouse_id] || "",
      product_id: params[:product_id] || "",
      status: params[:status] || "",
      scheduled_from: params[:scheduled_from] || "",
      scheduled_to: params[:scheduled_to] || ""
    }
  end
end
