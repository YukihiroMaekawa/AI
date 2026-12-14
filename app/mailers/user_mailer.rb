# frozen_string_literal: true

# ユーザー認証メール。開発環境では letter_opener で内容を確認する
# （本番SMTPは未設定。config/environments/development.rb 参照）。
class UserMailer < ApplicationMailer
# 認証リンク（有効期限1時間・1回だけ使える）
def confirmation_link(user, token)
@user = user
@confirmation_url = confirmation_url(token: token)
mail(to: user.email, subject: "アカウント認証のお願い")
end

# 6桁確認コード（制限時間60秒・1回だけ使える）。リンクとは別メールで送る
def confirmation_code(user, code)
@user = user
@code = code
mail(to: user.email, subject: "確認コード")
end
end
