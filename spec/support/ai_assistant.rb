# frozen_string_literal: true

# AIアシスタントのスペック用ヘルパー。会話はユーザー所有、ツールは
# 画面権限で出し分けるため、全画面使える管理者と、画面を絞った
# ユーザーを作れるようにする。
module AiAssistantHelpers
  # リクエストスペックの共通ログイン（login_id "admin"）と同じ管理者
  def ai_admin
    user = User.find_or_initialize_by(login_id: "admin")
    user.assign_attributes(name: "管理者", role: Role.admin_role, active: true,
                           password: AuthenticationHelpers::TEST_PASSWORD)
    user.save!
    user
  end

  def ai_user_with_screens(screen_keys, login_id: "ai-staff")
    role = Role.create!(name: "AI担当-#{login_id}")
    role.replace_screen_keys!(screen_keys)
    User.create!(login_id: login_id, name: "担当者", role: role,
                 password: AuthenticationHelpers::TEST_PASSWORD)
  end
end

RSpec.configure do |config|
  config.include AiAssistantHelpers
end
