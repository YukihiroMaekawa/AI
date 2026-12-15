# frozen_string_literal: true

# 画面リクエストスペックの共通ログイン。
# 既定では管理者ユーザーでログインした状態で各exampleを始める。
# 未ログイン・権限なしの検証は metadata に unauthenticated: true を付け、
# 自前で sign_in_as を呼ぶ（api_v1 のスペックはAPIキー認証のため対象外）。
module AuthenticationHelpers
  TEST_PASSWORD = "password1234"

  def create_admin_user(email: "admin@example.com")
    # db:seed 済みのDBでも使えるよう、既存の管理者がいれば再利用する
    user = User.find_or_initialize_by(email: email)
    user.assign_attributes(name: "管理者", role: Role.admin_role, active: true, confirmed_at: Time.current)
    # 既に同じパスワードなら再設定しない（パスワード変更でログイン済み
    # セッションが失効するため。シード済みDBの初期パスワード対策で確認する）
    unless user.password_digest.present? && user.authenticate(TEST_PASSWORD)
      user.password = TEST_PASSWORD
      user.password_confirmation = TEST_PASSWORD
    end
    user.save!
    user
  end

  # 指定画面に全操作（参照・追加・編集・削除）権限を持つユーザーを作る。
  # 操作を絞りたい場合は operations に操作キー配列を渡す
  def create_user_with_screens(screen_keys, email: "staff@example.com", role_name: "担当者",
                               operations: ScreenCatalog.operation_keys)
    role = Role.create!(name: role_name)
    role.replace_permissions!(screen_keys.to_h { |key| [ key, operations ] })
    User.create!(email: email, name: "担当者", role: role, confirmed_at: Time.current,
                 password: TEST_PASSWORD, password_confirmation: TEST_PASSWORD)
  end

  def sign_in_as(user)
    post login_path, params: { email: user.email, password: TEST_PASSWORD }
  end
end

RSpec.configure do |config|
  config.include AuthenticationHelpers, type: :request

  config.before(type: :request) do |example|
    next if example.metadata[:unauthenticated]
    next if example.metadata[:file_path].include?("api_v1")

    sign_in_as(create_admin_user)
  end
end
