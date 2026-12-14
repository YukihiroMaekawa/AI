# frozen_string_literal: true

module Users
  # 6桁確認コードの発行。認証リンクを開いたときと再送時に、
  # リンクとは別メールで送る。コードはダイジェストだけを保存し、
  # 制限時間は60秒、再送すると前のコードは無効になる。
  class ConfirmationCodeIssuer
    def self.call(user)
      new(user).call
    end

    def initialize(user)
      @user = user
    end

    def call
      code = format("%06d", SecureRandom.random_number(1_000_000))
      # update_columns: ダイジェスト更新自体は監査の変更行にしない
      # （発行の操作は下で明示的に記録する）
      @user.update_columns(
        confirmation_code_digest: User.digest("#{@user.id}:#{code}"),
        confirmation_code_sent_at: Time.current,
        confirmation_code_attempts: 0
      )
      UserMailer.confirmation_code(@user, code).deliver_now
      ConfirmationAudit.record!(@user, "issue_confirmation_code")
      code
    end
  end
end
