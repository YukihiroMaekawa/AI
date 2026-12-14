# frozen_string_literal: true

module Users
  # 認証リンクの発行・再発行。トークンは平文をメールでのみ渡し、
  # DBにはダイジェストだけを保存する。再発行すると古いリンクと
  # 発行済みの確認コードは無効になり、期限は発行時点から1時間になる。
  class ConfirmationLinkIssuer
    def self.call(user, reissue: false)
      new(user, reissue: reissue).call
    end

    def initialize(user, reissue: false)
      @user = user
      @reissue = reissue
    end

    def call
      token = SecureRandom.urlsafe_base64(32)
      # update_columns: ダイジェスト更新自体は監査の変更行にしない
      # （発行の操作は下で明示的に記録する）
      @user.update_columns(
        confirmation_token_digest: User.digest(token),
        confirmation_sent_at: Time.current,
        confirmation_code_digest: nil,
        confirmation_code_sent_at: nil,
        confirmation_code_attempts: 0,
        confirmation_code_issue_count: 0,
        confirmation_code_total_attempts: 0
      )
      UserMailer.confirmation_link(@user, token).deliver_now
      ConfirmationAudit.record!(@user, @reissue ? "reissue_confirmation" : "issue_confirmation")
      token
    end
  end
end
