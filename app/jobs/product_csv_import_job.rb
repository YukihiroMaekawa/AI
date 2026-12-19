# frozen_string_literal: true

# 商品CSV取り込みのワーカ処理。実処理は CsvImportJob が担い、
# ここは使うインポーターの差し替えだけを行う。
class ProductCsvImportJob < CsvImportJob
  self.importer_class = Products::ProductCsvImporter
end
