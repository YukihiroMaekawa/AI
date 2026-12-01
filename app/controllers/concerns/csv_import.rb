# frozen_string_literal: true

# CSV取り込みの入口（フォーム表示・取り込み開始・テンプレート配布）の共通処理。
# 実処理はインポーター（形式知識）とジョブ（バッチ実行）が担う。
# 対象ごとの差分はクラス属性でパラメータ化し、各コントローラは宣言と
# フォームへのパス（csv_import_form_path）だけを持つ。
module CsvImport
  extend ActiveSupport::Concern

  included do
    class_attribute :csv_importer_class, :csv_import_kind, :csv_import_job_class,
                    :csv_import_page, :csv_template_filename
  end

  def import_form
    render inertia: self.class.csv_import_page, props: {}
  end

  def import_csv
    file = params[:file]
    if file.blank?
      redirect_to csv_import_form_path, inertia: { errors: { file: "CSVファイルを選択してください" } }
      return
    end

    content = file.read
    batch = BatchStarter.start!(
      kind: self.class.csv_import_kind, job: self.class.csv_import_job_class,
      total_count: self.class.csv_importer_class.data_row_count(content),
      payload: content
    )
    redirect_to batch_run_path(batch), notice: "CSV取り込みをバッチで開始しました"
  end

  def template
    send_data self.class.csv_importer_class.template_csv,
              filename: self.class.csv_template_filename, type: "text/csv"
  end

  private

  # フォーム画面へのパス（対象ごとにルートが異なるため各コントローラで定義する）
  def csv_import_form_path
    raise NotImplementedError, "#{self.class} は csv_import_form_path を実装してください"
  end
end
