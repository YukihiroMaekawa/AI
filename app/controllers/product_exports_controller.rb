# frozen_string_literal: true

# 商品CSVエクスポートの入口。絞り込み条件は商品マスター一覧と同一にする。
class ProductExportsController < ApplicationController
  include CsvExport

  self.csv_exporter_class = Products::ProductCsvExporter
  self.csv_export_filename_prefix = "products"

  private

  def csv_export_scope
    Product.with_variants.search(**filter_params_for(Product))
  end
end
