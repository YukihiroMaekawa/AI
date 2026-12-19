# frozen_string_literal: true

# CSV取り込みの入口（フォーム表示・取り込み開始・テンプレート配布）の共通処理。
# 実処理はインポーター（形式知識）とジョブ（バッチ実行）が担う。
# 対象ごとの差分はクラス属性でパラメータ化し、各コントローラは宣言と
# フォームへのパス（csv_import_form_path）だけを持つ。
# ファイルサイズ・データ行数の上限（BaseCsvImporter の定数が正）は
# バッチ履歴に本文を保存する前にここで弾く。
module CsvImport
  extend ActiveSupport::Concern

  included do
    class_attribute :csv_importer_class, :csv_import_kind, :csv_import_job_class,
                    :csv_import_page, :csv_template_filename
  end

  def import_form
    render inertia: self.class.csv_import_page,
           props: { columns_text: self.class.csv_importer_class.columns_text,
                    limits_text: self.class.csv_importer_class.limits_text }
  end

  def import_csv
    file = params[:file]
    return reject_import("CSVファイルを選択してください") if file.blank?
    return reject_import(too_large_message) if file.size > importer_class::MAX_FILE_BYTES

    content = file.read
    if importer_class.data_row_count(content) > importer_class::MAX_DATA_ROWS
      return reject_import(too_many_rows_message)
    end

    batch = BatchStarter.call(
      kind: self.class.csv_import_kind, job: self.class.csv_import_job_class,
      total_count: importer_class.data_row_count(content),
      payload: content
    )
    redirect_to batch_run_path(batch), notice: "CSV取り込みをバッチで開始しました"
  end

  def template
    send_data self.class.csv_importer_class.template_csv,
              filename: self.class.csv_template_filename, type: "text/csv"
  end

  private

  def importer_class
    self.class.csv_importer_class
  end

  def reject_import(message)
    redirect_to csv_import_form_path, inertia: { errors: { file: message } }
  end

  def too_large_message
    "CSVファイルが大きすぎます（#{importer_class.limits_text}）"
  end

  def too_many_rows_message
    "データ行数が多すぎます（#{importer_class.limits_text}）"
  end

  # フォーム画面へのパス（対象ごとにルートが異なるため各コントローラで定義する）
  def csv_import_form_path
    raise NotImplementedError, "#{self.class} は csv_import_form_path を実装してください"
  end
end
