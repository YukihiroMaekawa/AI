# frozen_string_literal: true

# 入庫予定CSVエクスポートの入口。絞り込み条件は入庫予定一覧と同一にする。
class InboundScheduleExportsController < ApplicationController
  include CsvExport

  self.csv_exporter_class = Inbound::InboundScheduleCsvExporter
  self.csv_export_filename_prefix = "inbound_schedules"

  private

  def csv_export_scope
    InboundSchedule.filtered(**filter_params_for(InboundSchedule)).order(:scheduled_date, :schedule_number)
  end
end
