# frozen_string_literal: true

module ApplicationCable
  # ログイン済みユーザーだけ接続できる（ログイン時に置く署名付きクッキーで判定）。
  # ログイン時点のパスワード変更時刻もクッキーにあり、
  # ログイン後にパスワードが変更された接続は受け付けない。
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      self.current_user = find_verified_user
      reject_unauthorized_connection unless current_user
    end

    private

    def find_verified_user
      user_id = cookies.signed[:user_id]
      stamp = cookies.signed[:password_stamp]
      return nil unless user_id && stamp

      user = User.active.includes(:role).find_by(id: user_id)
      return nil unless user
      return nil if user.password_stamp > stamp.to_i

      user
    end
  end
end
