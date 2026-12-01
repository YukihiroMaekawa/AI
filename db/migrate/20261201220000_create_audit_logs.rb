# frozen_string_literal: true

# 監査ログ。全操作（画面・API・バッチ・Webhook送信、参照を含む）を
# 「いつ・どの経路で・どの機能で・何を・結果」を1行に記録する。
# 保持期間は無期限（自動削除しない）。
class CreateAuditLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :audit_logs do |t|
      t.string :channel, null: false        # 経路: screen / api / batch / webhook
      t.string :feature, null: false        # 機能キー（AuditLog::FEATURES）
      t.string :action, null: false         # 操作キー（AuditLog::ACTIONS）
      t.string :subject_type                # 対象レコードの型（モデル変更行のみ）
      t.bigint :subject_id                  # 対象レコードのID
      t.string :subject_label               # 対象の表示名（削除後も辿れるようスナップショット）
      t.string :ip_address                  # 操作元IP（バッチ・Webhookは nil）
      t.string :http_method                 # リクエスト行のみ
      t.string :path                        # リクエスト行のみ
      t.string :result, null: false         # success / failure
      t.integer :status_code                # HTTPステータス（リクエスト行のみ）
      t.jsonb :field_changes, null: false, default: {} # 変更前後の値 { 項目 => [前, 後] }
      t.jsonb :details, null: false, default: {}   # 付帯情報（バッチID・配送IDなど）
      t.timestamps
    end
    add_index :audit_logs, :created_at
    add_index :audit_logs, :feature
    add_index :audit_logs, :channel
    add_index :audit_logs, %i[subject_type subject_id]
  end
end
