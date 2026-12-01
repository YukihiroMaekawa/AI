# frozen_string_literal: true

# CSVエクスポートの入口（ダウンロード応答）の共通処理。
# CSVの生成はエクスポーター（形式知識）が担い、コントローラは
# 一覧と同じ絞り込み条件でスコープを組み立てて渡すだけにする。
# ページングは適用せず、条件に合う全件を出す。
# 対象ごとの差分はクラス属性（エクスポーター・ファイル名接頭辞）と
# csv_export_scope（絞り込みスコープ）でパラメータ化する。
module CsvExport
  extend ActiveSupport::Concern

  included do
    class_attribute :csv_exporter_class, :csv_export_filename_prefix
  end

  def export
    send_data self.class.csv_exporter_class.export(csv_export_scope),
              filename: "#{self.class.csv_export_filename_prefix}_#{Time.zone.today.strftime('%Y%m%d')}.csv",
              type: "text/csv"
  end

  private

  # 一覧と同じ絞り込み条件のスコープ（ページングなし）を返す
  def csv_export_scope
    raise NotImplementedError, "#{self.class} は csv_export_scope を実装してください"
  end
end
