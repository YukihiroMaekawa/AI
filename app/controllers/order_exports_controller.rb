# frozen_string_literal: true

# 注文CSVエクスポートの入口。絞り込み条件は注文一覧と同一にする。
class OrderExportsController < ApplicationController
  include CsvExport

  self.csv_exporter_class = Orders::OrderCsvExporter
  self.csv_export_filename_prefix = "orders"

  private

  def csv_export_scope
    Order.filtered(**filter_params_for(Order)).order(:delivery_date, :order_number)
  end
end
