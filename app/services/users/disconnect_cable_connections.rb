# frozen_string_literal: true

module Users
  # 指定ユーザーの Action Cable 接続を全サーバーで切断する。
  # ログアウト・無効化・パスワード変更・削除のときに使う。
  # 切断後にクライアントが再接続を試みても、接続時判定
  # （ApplicationCable::Connection）で改めて検証されるため、
  # クッキーが無効になっていれば受け付けられない。
  # Redis 障害などで切断に失敗しても、ログアウトや更新自体は止めない
  # （接続は最大でもログインから12時間で新規接続を受け付けなくなる）。
  class DisconnectCableConnections
    def self.call(user, server: ActionCable.server)
      new(user, server: server).call
    end

    def initialize(user, server: ActionCable.server)
      @user = user
      @server = server
    end

    def call
      return unless @user

      @server.remote_connections.where(current_user: @user).disconnect
    rescue => e
      Rails.logger.error("Action Cable接続の切断に失敗しました: #{e.class}: #{e.message}")
    end
  end
end
