# frozen_string_literal: true

# 商品CSV取り込みの入口。共通処理は CsvImport concern が担い、
# ここは商品固有のパラメータ宣言だけを持つ。
# 権限・監査は商品マスター画面（products）に寄せる（ScreenCatalog）。
class ProductImportsController < ApplicationController
  include CsvImport

  self.csv_importer_class = Products::ProductCsvImporter
  self.csv_import_kind = "product_csv_import"
  self.csv_import_job_class = ProductCsvImportJob
  self.csv_import_page = "products/import"
  self.csv_template_filename = "products_template.csv"

  private

  def csv_import_form_path
    import_products_path
  end
end
