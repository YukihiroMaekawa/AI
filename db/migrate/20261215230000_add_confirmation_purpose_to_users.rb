# frozen_string_literal: true

# 認証リンク＋確認コードの仕組みを、アカウント認証（登録時の有効化）と
# パスワード再設定（プロフィール画面から本人が申請）で共用するため、
# 発行中のリンクがどちらの用途かを保持する。
# 既存の発行中リンクはアカウント認証として移行する。
class AddConfirmationPurposeToUsers < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :confirmation_purpose, :string
    execute <<~SQL
      UPDATE users SET confirmation_purpose = 'confirmation'
      WHERE confirmation_token_digest IS NOT NULL
    SQL
    add_check_constraint :users,
                         "confirmation_purpose IS NULL OR " \
                         "confirmation_purpose IN ('confirmation', 'password_reset')",
                         name: "users_confirmation_purpose_valid"
  end

  def down
    remove_check_constraint :users, name: "users_confirmation_purpose_valid"
    remove_column :users, :confirmation_purpose
  end
end
