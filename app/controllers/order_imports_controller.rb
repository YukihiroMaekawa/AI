# frozen_string_literal: true

# 注文CSV取り込みの入口。共通処理は CsvImport concern が担い、
# ここは注文固有のパラメータ宣言だけを持つ。
class OrderImportsController < ApplicationController
  include CsvImport

  self.csv_importer_class = Orders::OrderCsvImporter
  self.csv_import_kind = "csv_import"
  self.csv_import_job_class = CsvImportJob
  self.csv_import_page = "orders/import"
  self.csv_template_filename = "orders_template.csv"

  private

  def csv_import_form_path
    import_orders_path
  end
end
