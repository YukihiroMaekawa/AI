# frozen_string_literal: true

# 入庫予定CSV取り込みの入口。共通処理は CsvImport concern が担い、
# ここは入庫予定固有のパラメータ宣言だけを持つ。
class InboundImportsController < ApplicationController
  include CsvImport

  self.csv_importer_class = Inbound::InboundCsvImporter
  self.csv_import_kind = "inbound_csv_import"
  self.csv_import_job_class = InboundCsvImportJob
  self.csv_import_page = "inbound_schedules/import"
  self.csv_template_filename = "inbound_schedules_template.csv"

  private

  def csv_import_form_path
    import_inbound_schedules_path
  end
end
