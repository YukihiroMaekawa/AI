# frozen_string_literal: true

# パスワード変更時刻。ログイン後にパスワードが変更されたセッションを
# 失効させる判定に使う。既存ユーザーは認証完了時刻（パスワード設定時刻）
# で埋め、既存セッションを一斉に切らないようにする。
class AddPasswordChangedAtToUsers < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :password_changed_at, :datetime
    execute <<~SQL
      UPDATE users
      SET password_changed_at = COALESCE(confirmed_at, created_at)
      WHERE password_digest IS NOT NULL
    SQL
  end

  def down
    remove_column :users, :password_changed_at
  end
end
