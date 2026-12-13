# frozen_string_literal: true

# 在庫CSVエクスポートの入口。絞り込み条件は在庫一覧と同一にする。
class StockExportsController < ApplicationController
  include CsvExport

  self.csv_exporter_class = Inventory::StockCsvExporter
  self.csv_export_filename_prefix = "stocks"

  private

  def csv_export_scope
    Stock.search(**filter_params_for(Stock))
  end
end
