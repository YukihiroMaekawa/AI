# frozen_string_literal: true

# 新しい入金CSVを見つけ、ファイルごとに履歴付きのバッチを投入する。
class Payments::ScheduleImports
  def self.call(client:)
    unless client.enabled?
      raise Payments::ImportStorageClient::NotConfigured,
            "入金データ取り込みは無効です。GCS接続設定またはPAYMENT_IMPORT_LOCAL_DIRを確認してください"
    end

    client.files.each do |entry|
      schedule_file(entry)
    end
  end

  def self.schedule_file(entry)
    PaymentImportFile.transaction do
      file = PaymentImportFile.find_or_create_by!(object_key: entry.object_key) do |record|
        record.payment_method = entry.payment_method
      end
      next unless file.previously_new_record?

      BatchStarter.call(
        kind: "payment_csv_import",
        job: PaymentImportJob,
        input: { file_id: file.id, trigger: "auto" }
      )
    end
  rescue ActiveRecord::RecordNotUnique
    nil
  end
  private_class_method :schedule_file
end
