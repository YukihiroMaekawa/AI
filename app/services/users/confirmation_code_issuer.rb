# frozen_string_literal: true

module Users
  # 6桁確認コードの発行。認証リンクを開いたときと再送時に、
  # リンクとは別メールで送る。コードはダイジェストだけを保存し、
  # 制限時間は60秒、再送すると前のコードは無効になる。
  # 再送にはクールダウンと、リンク1件あたりの発行回数上限がある。
  # 失敗回数は再送でリセットせず、リンク単位で累積する。
  class ConfirmationCodeIssuer
    Result = Struct.new(:status, keyword_init: true) do
      def issued?
        status == :issued
      end

      def reused?
        status == :reused
      end
    end

    def self.call(user, reuse_valid: false)
      new(user, reuse_valid: reuse_valid).call
    end

    def initialize(user, reuse_valid: false)
      @user = user
      @reuse_valid = reuse_valid
    end

    def call
      code = nil
      result = nil
      # 同時再送でクールダウン・発行上限をすり抜けないよう行ロック内で判定する
      @user.with_lock do
        @user.reload
        result = blocked_result
        next if result

        code = issue!
        result = Result.new(status: :issued)
      end
      deliver(code) if code
      result
    end

    private

    # 発行できない場合はその理由を、発行できる場合は nil を返す
    def blocked_result
      return Result.new(status: :invalid_link) unless @user.confirmation_link_valid?
      # リンクを開き直しただけでは再発行しない（プリフェッチ対策も兼ねる）
      return Result.new(status: :reused) if @reuse_valid && @user.confirmation_code_valid?
      return Result.new(status: :limit_reached) if issue_limit_reached?
      return Result.new(status: :cooldown) if cooling_down?

      nil
    end

    def issue_limit_reached?
      @user.confirmation_code_issue_count >= User::CONFIRMATION_CODE_MAX_ISSUES ||
        @user.confirmation_code_total_attempts >= User::CONFIRMATION_CODE_MAX_TOTAL_ATTEMPTS
    end

    def cooling_down?
      sent_at = @user.confirmation_code_sent_at
      sent_at.present? && sent_at > Time.current - User::CONFIRMATION_CODE_RESEND_COOLDOWN
    end

    def issue!
      code = format("%06d", SecureRandom.random_number(1_000_000))
      # update_columns: ダイジェスト更新自体は監査の変更行にしない
      # （発行の操作は下で明示的に記録する）。
      # 失敗回数（累積）は再送でリセットしない
      @user.update_columns(
        confirmation_code_digest: User.digest("#{@user.id}:#{code}"),
        confirmation_code_sent_at: Time.current,
        confirmation_code_attempts: 0,
        confirmation_code_issue_count: @user.confirmation_code_issue_count + 1
      )
      code
    end

    def deliver(code)
      UserMailer.confirmation_code(@user, code).deliver_now
      ConfirmationAudit.record!(@user, "issue_confirmation_code")
    end
  end
end
