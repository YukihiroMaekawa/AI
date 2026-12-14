# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

# 廃棄理由マスターの初期データ（期限切れ・破損）。
# 期限切れ理由はコード（expired）で判定するため、コードを正とする
DisposalReason.find_or_create_by!(code: "expired") { |reason| reason.name = "期限切れ" }
DisposalReason.find_or_create_by!(code: "damaged") { |reason| reason.name = "破損" }

# 返品理由マスターの初期データ
ReturnReason.find_or_create_by!(code: "defective") { |reason| reason.name = "不良品" }
ReturnReason.find_or_create_by!(code: "wrong_delivery") { |reason| reason.name = "誤配送" }
ReturnReason.find_or_create_by!(code: "transit_damage") { |reason| reason.name = "配送破損" }
ReturnReason.find_or_create_by!(code: "customer") { |reason| reason.name = "顧客都合" }

# ロール権限の初期データ。admin（管理者）ロールは全画面アクセス可・編集不可。
admin_role = Role.admin_role

# 初期管理者ユーザー。パスワードは環境変数 INITIAL_ADMIN_PASSWORD で指定する。
# 開発・テスト環境では未指定時に admin1234 を使う（本番では必ず指定すること。
# 未指定の本番ではユーザーを作らない＝ログインできない状態で止める）。
initial_admin_password = ENV["INITIAL_ADMIN_PASSWORD"].presence
initial_admin_password ||= "admin1234" unless Rails.env.production?
if initial_admin_password
  User.find_or_create_by!(email: "admin@example.com") do |user|
    user.name = "管理者"
    user.role = admin_role
    user.password = initial_admin_password
    user.password_confirmation = initial_admin_password
    user.confirmed_at = Time.current
  end
end
