# frozen_string_literal: true

# 顧客へのお知らせメール。開発環境では letter_opener で内容を確認する
# （本番SMTPは未設定。config/environments/development.rb 参照）。
class CustomerMailer < ApplicationMailer
  def notification(delivery)
    @customer = delivery.customer
    @body = delivery.customer_mail_campaign.body
    mail(to: delivery.email, subject: delivery.customer_mail_campaign.subject)
  end
end
