# frozen_string_literal: true

# 入庫予定CSV取り込みの入口（フォーム表示・取り込み開始・テンプレート配布）。
# 実処理は InboundCsvImporter（形式知識）と InboundCsvImportJob（バッチ実行）が担う。
class InboundImportsController < ApplicationController
  def import_form
    result = session.delete(:import_result)
    render inertia: "inbound_schedules/import", props: { result: result }
  end

  def import_csv
    file = params[:file]
    if file.blank?
      redirect_to import_inbound_schedules_path, inertia: { errors: { file: "CSVファイルを選択してください" } }
      return
    end

    content = file.read
    batch = BatchStarter.start!(
      kind: "inbound_csv_import", job: InboundCsvImportJob,
      total_count: InboundCsvImporter.data_row_count(content),
      payload: content
    )
    redirect_to batch_run_path(batch), notice: "CSV取り込みをバッチで開始しました"
  end

  def template
    send_data InboundCsvImporter.template_csv, filename: "inbound_schedules_template.csv", type: "text/csv"
  end
end
