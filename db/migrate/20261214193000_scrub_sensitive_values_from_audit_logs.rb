# frozen_string_literal: true

# 監査ログへ複製されていた機微な値を既存行から取り除く。
# BatchRun の payload（CSV本文全体。配送先氏名・住所・電話を含む）・
# details・input・error_message、Supplier の address、Webhook の url が
# field_changes に残っているため、キーごと削除する。
# バッチ失敗行の details["error"] も入力内容を含み得るため合わせて消す。
# 今後の記録は各モデルの audit_excluded_attributes で除外される。
class ScrubSensitiveValuesFromAuditLogs < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      UPDATE audit_logs
      SET field_changes = field_changes - 'payload' - 'details' - 'input' - 'error_message'
      WHERE subject_type = 'BatchRun'
        AND field_changes ?| ARRAY['payload', 'details', 'input', 'error_message']
    SQL
    execute <<~SQL
      UPDATE audit_logs
      SET field_changes = field_changes - 'address'
      WHERE subject_type = 'Supplier' AND field_changes ? 'address'
    SQL
    execute <<~SQL
      UPDATE audit_logs
      SET field_changes = field_changes - 'url'
      WHERE subject_type = 'Webhook' AND field_changes ? 'url'
    SQL
    execute <<~SQL
      UPDATE audit_logs
      SET details = details - 'error'
      WHERE feature = 'batch_runs' AND details ? 'error'
    SQL
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "削除した監査ログの値は復元できません"
  end
end
