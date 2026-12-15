# frozen_string_literal: true

# AIアシスタントのスペック用ヘルパー。会話はユーザー所有、ツールは
# 画面権限で出し分けるため、全画面使える管理者と、画面を絞った
# ユーザーを作れるようにする。
module AiAssistantHelpers
  # リクエストスペックの共通ログイン（admin@example.com）と同じ管理者
  def ai_admin
    user = User.find_or_initialize_by(email: "admin@example.com")
    user.assign_attributes(name: "管理者", role: Role.admin_role, active: true, confirmed_at: Time.current)
    # 既に同じパスワードなら再設定しない（パスワード変更でログイン済み
    # セッションが失効するため）
    unless user.password_digest.present? &&
           user.authenticate(AuthenticationHelpers::TEST_PASSWORD)
      user.password = AuthenticationHelpers::TEST_PASSWORD
    end
    user.save!
    user
  end

  def ai_user_with_screens(screen_keys, email: "ai-staff@example.com")
    role = Role.create!(name: "AI担当-#{email}")
    role.replace_permissions!(screen_keys.to_h { |key| [ key, ScreenCatalog.operation_keys ] })
    User.create!(email: email, name: "担当者", role: role, confirmed_at: Time.current,
                 password: AuthenticationHelpers::TEST_PASSWORD)
  end
end

RSpec.configure do |config|
  config.include AiAssistantHelpers
end
