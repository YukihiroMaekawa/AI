# frozen_string_literal: true

module Users
  # 認証まわりの監査ログ記録（リンク発行・再発行、コード発行、認証完了・失敗）。
  # トークン・コード自体は記録しない。ダイジェスト更新は update_columns で
  # モデル監査の変更行にせず、発行・失敗の操作をここで明示的に1行残す。
  module ConfirmationAudit
    module_function

    def record!(user, action, result: "success")
      return unless AuditContext.active?

      AuditLog.record!(
        channel: AuditContext.channel, feature: "users", action: action,
        result: result, subject: user,
        ip_address: AuditContext.ip_address,
        http_method: AuditContext.http_method, path: AuditContext.path
      )
      AuditContext.count_change!
    rescue => e
      Rails.logger.error("監査ログの記録に失敗しました: #{e.class}: #{e.message}")
    end
  end
end
