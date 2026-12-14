# frozen_string_literal: true

module Users
  # 認証リンク＋確認コードによる有効化。本人がパスワードを設定し、
  # 認証完了でトークンとコードは消える（どちらも1回だけ使える）。
  # コードの失敗は回数を数え、上限に達したらコードを無効にする。
  class AccountConfirmer
    Result = Struct.new(:success, :user, :error, keyword_init: true) do
      def success?
        success
      end
    end

    INVALID_MESSAGE = "認証リンクまたは確認コードが正しくないか、有効期限が切れています"

    def self.call(token:, code:, password:, password_confirmation:)
      new(token: token, code: code, password: password,
          password_confirmation: password_confirmation).call
    end

    def initialize(token:, code:, password:, password_confirmation:)
      @token = token
      @code = code.to_s.strip
      @password = password.to_s
      @password_confirmation = password_confirmation.to_s
    end

    def call
      user = User.find_by_confirmation_token(@token)
      return failure(nil) unless user&.confirmation_link_valid?
      return failure(user, "パスワードを入力してください") if @password.blank?
      if @password != @password_confirmation
        return failure(user, "パスワード（確認）がパスワードと一致しません")
      end
      return failure(user, "パスワードは72文字以内で入力してください") if @password.length > 72

      confirm(user)
    end

    private

    def confirm(user)
      result = nil
      user.with_lock do
        # ロック待ちの間に再発行・認証完了していたら、古いリンクでは進めない
        user.reload
        if !user.confirmation_link_valid? ||
           user.confirmation_token_digest != User.digest(@token.to_s)
          result = failure(user)
        elsif code_valid?(user)
          user.update!(
            password: @password, password_confirmation: @password_confirmation,
            confirmed_at: Time.current,
            confirmation_token_digest: nil, confirmation_sent_at: nil,
            confirmation_code_digest: nil, confirmation_code_sent_at: nil,
            confirmation_code_attempts: 0
          )
          result = Result.new(success: true, user: user)
        else
          register_failed_attempt(user)
          result = failure(user)
        end
      end
      result
    end

    def code_valid?(user)
      return false if user.confirmation_code_digest.blank? ||
                      user.confirmation_code_sent_at.blank?
      return false if user.confirmation_code_sent_at <=
                      Time.current - User::CONFIRMATION_CODE_TTL
      return false if user.confirmation_code_attempts >= User::CONFIRMATION_CODE_MAX_ATTEMPTS

      ActiveSupport::SecurityUtils.secure_compare(
        user.confirmation_code_digest, User.digest("#{user.id}:#{@code}")
      )
    end

    # 失敗回数を数え、上限に達したらコード自体を無効にする
    def register_failed_attempt(user)
      attempts = user.confirmation_code_attempts + 1
      attrs = { confirmation_code_attempts: attempts }
      if attempts >= User::CONFIRMATION_CODE_MAX_ATTEMPTS
        attrs[:confirmation_code_digest] = nil
        attrs[:confirmation_code_sent_at] = nil
      end
      # update_columns: 失敗回数の更新自体は監査の変更行にしない
      user.update_columns(attrs)
    end

    def failure(user, message = INVALID_MESSAGE)
      ConfirmationAudit.record!(user, "confirm_account", result: "failure") if user
      Result.new(success: false, user: user, error: message)
    end
  end
end
