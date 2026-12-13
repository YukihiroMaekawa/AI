# frozen_string_literal: true

# 入庫予定CSV取り込みのワーカ処理。実処理は CsvImportJob が担い、
# ここは使うインポーターの差し替えだけを行う。
class InboundCsvImportJob < CsvImportJob
  self.importer_class = Inbound::InboundCsvImporter
end
