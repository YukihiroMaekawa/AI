# frozen_string_literal: true

# 顧客へのお知らせメール。開発環境では letter_opener で内容を確認する
# （本番SMTPは未設定。config/environments/development.rb 参照）。
class CustomerMailer < ApplicationMailer
  def notification(delivery)
    @customer = delivery.customer
    @body = delivery.customer_mail_campaign.body
    mail(to: delivery.email, subject: delivery.customer_mail_campaign.subject)
  end

  # ポイント失効前通知。対象ロットの残りポイントと有効期限を知らせる
  def point_expiry_notice(notice)
    @notice = notice
    @lot = notice.point_lot
    @customer = @lot.customer
    mail(to: notice.email,
         subject: "ポイントの有効期限が近づいています" \
                  "（#{@lot.remaining_points}pt・#{@lot.expires_on}まで）")
  end
end
