# frozen_string_literal: true

# 注文CSVエクスポートの入口。絞り込み条件は注文一覧と同一にする。
class OrderExportsController < ApplicationController
  include CsvExport

  self.csv_exporter_class = OrderCsvExporter
  self.csv_export_filename_prefix = "orders"

  private

  def csv_export_scope
    Order.filtered(**filter_params).order(:delivery_date, :order_number)
  end

  def filter_params
    {
      order_number: params[:order_number] || "",
      product_id: params[:product_id] || "",
      recipient_name: params[:recipient_name] || "",
      status: params[:status] || "",
      delivery_from: params[:delivery_from] || "",
      delivery_to: params[:delivery_to] || ""
    }
  end
end
