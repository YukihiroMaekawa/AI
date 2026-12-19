# frozen_string_literal: true

module ApplicationCable
  # ログイン済みユーザーだけ接続できる（ログイン時に置く署名付きクッキーで判定）。
  # ログイン時点のパスワード変更時刻もクッキーにあり、
  # ログイン後にパスワードが変更された接続は受け付けない。
  # ログイン時刻もクッキーにあり、ログインから12時間
  # （Authentication::SESSION_LIFETIME）を過ぎた接続は受け付けない。
  # クッキーのブラウザ側期限だけに頼らず、コピーされたクッキーを
  # 期限後に再利用されてもサーバー側で弾く。
  # ログイン時刻の記録が無いクッキー（導入前にログインしたもの）は
  # 確認できないため受け付けない（fail-closed）。
  class Connection < ActionCable::Connection::Base
    identified_by :current_user, :driver_session

    def connect
      self.current_user = find_verified_user
      self.driver_session = find_verified_driver_session
      reject_unauthorized_connection unless current_user || driver_session
    end

    private

    def find_verified_user
      user_id = cookies.signed[:user_id]
      stamp = cookies.signed[:password_stamp]
      signed_in_at = cookies.signed[:signed_in_at]
      return nil unless user_id && stamp
      return nil unless session_within_lifetime?(signed_in_at)

      user = User.active.confirmed.includes(:role).find_by(id: user_id)
      return nil unless user
      return nil if user.password_stamp > stamp.to_i

      user
    end

    def find_verified_driver_session
      token = request.headers["HTTP_SEC_WEBSOCKET_PROTOCOL"].to_s
                    .split(",").map(&:strip)
                    .find { |protocol| protocol.start_with?("driver-session.") }
                    &.delete_prefix("driver-session.")
      DriverSession.active_for_token(token)
    end

    # 画面セッションの期限判定（Authentication#session_expired?）と同じ境界。
    # 未来のログイン時刻は時計のずれ等で確認できないため受け付けない
    def session_within_lifetime?(signed_in_at)
      return false unless signed_in_at

      signed_in_at = signed_in_at.to_i
      now = Time.current.to_i
      signed_in_at.positive? && signed_in_at <= now &&
        now < signed_in_at + Authentication::SESSION_LIFETIME.to_i
    end
  end
end
