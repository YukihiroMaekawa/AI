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
