# frozen_string_literal: true

# ログインIDをメールアドレスにし、認証リンク＋確認コードで有効化する形へ移す。
# 既存ユーザーは認証済みとして引き継ぎ、メール形式でない旧ログインIDには
# @example.com を付けてメール形式にする（初期管理者 admin は
# admin@example.com になる）。パスワードは認証完了時に本人が設定するため、
# 未認証ユーザーはパスワードダイジェストを持たない。
class AddEmailConfirmationToUsers < ActiveRecord::Migration[8.1]
  def up
    rename_column :users, :login_id, :email
    change_column_null :users, :password_digest, true
    add_column :users, :confirmed_at, :datetime
    add_column :users, :confirmation_token_digest, :string
    add_column :users, :confirmation_sent_at, :datetime
    add_column :users, :confirmation_code_digest, :string
    add_column :users, :confirmation_code_sent_at, :datetime
    add_column :users, :confirmation_code_attempts, :integer, default: 0, null: false
    add_index :users, :confirmation_token_digest, unique: true

    execute <<~SQL
      UPDATE users
      SET email = email || '@example.com'
      WHERE email NOT LIKE '%@%'
    SQL
    execute "UPDATE users SET confirmed_at = created_at"
  end

  def down
    remove_index :users, :confirmation_token_digest
    remove_column :users, :confirmation_code_attempts
    remove_column :users, :confirmation_code_sent_at
    remove_column :users, :confirmation_code_digest
    remove_column :users, :confirmation_sent_at
    remove_column :users, :confirmation_token_digest
    remove_column :users, :confirmed_at
    # 未認証ユーザーはパスワードを持たないため、戻す場合は削除する
    execute "DELETE FROM users WHERE password_digest IS NULL"
    change_column_null :users, :password_digest, false
    rename_column :users, :email, :login_id
  end
end
