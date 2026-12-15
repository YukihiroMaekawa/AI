# frozen_string_literal: true

module Users
  # 認証リンクの発行・再発行。用途はアカウント認証（confirmation）と
  # パスワード再設定（password_reset）の2つで、発行条件だけが違う
  # （認証は未認証のとき、再設定は有効かつ認証済みのとき）。
  # トークンは平文をメールでのみ渡し、DBにはダイジェストだけを保存する。
  # 再発行すると古いリンクと発行済みの確認コードは無効になり、
  # 期限は発行時点から1時間になる。
  # 送信に失敗した場合は発行前の状態へ戻し（古いリンクは生きたまま）、
  # 失敗を結果で返す。呼び出し側は再発行を案内する。
  class ConfirmationLinkIssuer
    Result = Struct.new(:status, :token, keyword_init: true) do
      def delivered?
        status == :delivered
      end

      def already_confirmed?
        status == :already_confirmed
      end

      # 用途に合う状態でなくなっていた（認証完了・無効化など）
      def not_issuable?
        status == :not_issuable
      end
    end

    def self.call(user, reissue: false, purpose: "confirmation")
      new(user, reissue: reissue, purpose: purpose).call
    end

    def initialize(user, reissue: false, purpose: "confirmation")
      @user = user
      @reissue = reissue
      @purpose = purpose
    end

    def call
      token = nil
      previous = nil
      # 認証完了・確認コード発行と同じ行ロック内で再読込して判定する。
      # ロック待ちの間に認証が完了していたら、リンクを復活させない
      @user.with_lock do
        @user.reload
        next unless issuable?

        previous = confirmation_attributes
        token = SecureRandom.urlsafe_base64(32)
        update_digest(token)
      end
      return Result.new(status: unissuable_status) unless token

      deliver(token, previous)
    end

    private

    def password_reset?
      @purpose == "password_reset"
    end

    # 発行できる状態かどうか。ロック内で再読込した最新値で判定する
    def issuable?
      return @user.active? && @user.confirmed? if password_reset?

      !@user.confirmed?
    end

    # 発行できなかった理由。アカウント認証側は従来どおり
    # already_confirmed で返し、呼び出し側の案内文を変えない
    def unissuable_status
      password_reset? ? :not_issuable : :already_confirmed
    end

    def audit_action
      return "issue_password_reset" if password_reset?

      @reissue ? "reissue_confirmation" : "issue_confirmation"
    end

    def confirmation_attributes
      @user.slice(:confirmation_token_digest, :confirmation_sent_at, :confirmation_purpose,
                  :confirmation_code_digest, :confirmation_code_sent_at,
                  :confirmation_code_attempts, :confirmation_code_issue_count,
                  :confirmation_code_total_attempts)
    end

    def update_digest(token)
      # update_columns: ダイジェスト更新自体は監査の変更行にしない
      # （発行の操作は明示的に記録する）
      @user.update_columns(
        confirmation_token_digest: User.digest(token),
        confirmation_sent_at: Time.current,
        confirmation_purpose: @purpose,
        confirmation_code_digest: nil,
        confirmation_code_sent_at: nil,
        confirmation_code_attempts: 0,
        confirmation_code_issue_count: 0,
        confirmation_code_total_attempts: 0
      )
    end

    def deliver(token, previous)
      UserMailer.confirmation_link(@user, token, purpose: @purpose).deliver_now
      ConfirmationAudit.record!(@user, audit_action)
      Result.new(status: :delivered, token: token)
    rescue => e
      restore(previous, token)
      Rails.logger.error("認証リンクの送信に失敗しました: #{e.class}: #{e.message}")
      ConfirmationAudit.record!(@user, audit_action, result: "failure")
      Result.new(status: :delivery_failed)
    end

    # 送信失敗時は発行前の状態へ戻す。ただし、その間に別の再発行が
    # 済んでいたら（ダイジェストが変わっていたら）そちらを優先し触らない
    def restore(previous, token)
      return if previous.nil?

      User.where(id: @user.id, confirmation_token_digest: User.digest(token))
          .update_all(previous)
      @user.reload
    rescue => e
      Rails.logger.error("認証リンク発行の復旧に失敗しました: #{e.class}: #{e.message}")
    end
  end
end
