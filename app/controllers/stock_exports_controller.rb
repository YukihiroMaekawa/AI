# frozen_string_literal: true

# 在庫CSVエクスポートの入口。絞り込み条件は在庫一覧と同一にする。
class StockExportsController < ApplicationController
  include CsvExport

  self.csv_exporter_class = StockCsvExporter
  self.csv_export_filename_prefix = "stocks"

  private

  def csv_export_scope
    Stock.search(code: params[:code], name: params[:name],
                 location_id: params[:location_id],
                 warehouse_id: params[:warehouse_id])
  end
end
