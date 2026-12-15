# frozen_string_literal: true

# ユーザー認証メール。開発環境では letter_opener で内容を確認する
# （本番SMTPは未設定。config/environments/development.rb 参照）。
# アカウント認証とパスワード再設定で同じメールを共用し、
# 件名と本文だけ用途で切り替える。
class UserMailer < ApplicationMailer
  # 認証リンク（有効期限1時間・1回だけ使える）
  def confirmation_link(user, token, purpose: "confirmation")
    @user = user
    @password_reset = purpose == "password_reset"
    @confirmation_url = confirmation_url(token: token)
    subject = @password_reset ? "パスワード再設定のお願い" : "アカウント認証のお願い"
    mail(to: user.email, subject: subject)
  end

  # 6桁確認コード（制限時間60秒・1回だけ使える）。リンクとは別メールで送る
  def confirmation_code(user, code, purpose: "confirmation")
    @user = user
    @code = code
    @password_reset = purpose == "password_reset"
    mail(to: user.email, subject: "確認コード")
  end
end
