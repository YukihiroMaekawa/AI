# frozen_string_literal: true

# 注文CSV取り込みの入口（フォーム表示・取り込み開始・テンプレート配布）。
# 実処理は OrderCsvImporter（形式知識）と CsvImportJob（バッチ実行）が担う。
class OrderImportsController < ApplicationController
  def import_form
    result = session.delete(:import_result)
    render inertia: "orders/import", props: { result: result }
  end

  def import_csv
    file = params[:file]
    if file.blank?
      redirect_to import_orders_path, inertia: { errors: { file: "CSVファイルを選択してください" } }
      return
    end

    content = file.read
    batch = BatchStarter.start!(
      kind: "csv_import", job: CsvImportJob,
      total_count: OrderCsvImporter.data_row_count(content),
      payload: content
    )
    redirect_to batch_run_path(batch), notice: "CSV取り込みをバッチで開始しました"
  end

  def template
    send_data OrderCsvImporter.template_csv, filename: "orders_template.csv", type: "text/csv"
  end
end
