# frozen_string_literal: true

# 顧客メール通知の配信履歴の要約（件名と送信結果の集計のみ。
# 本文と宛先メールアドレスは含めない）
class AiAssistant::Tools::CustomerMails < AiAssistant::Tools::Base
  def self.definition
    {
      name: "customer_mails",
      description: "顧客へのメール通知の配信履歴（直近の配信ごとの件名・宛先数・" \
                   "送信済み・送信失敗・送信待ちの件数。本文と宛先アドレスは含まない）",
      parameters: { type: "OBJECT", properties: {} }
    }
  end

  def call
    campaigns = CustomerMailCampaign.recent.limit(LIMIT).to_a
    counts = CustomerMailDelivery.where(customer_mail_campaign_id: campaigns.map(&:id))
                                 .group(:customer_mail_campaign_id, :status).count
    {
      campaign_count: CustomerMailCampaign.count,
      campaigns: campaigns.map { |campaign| summary(campaign, counts) },
      chart: chart(campaigns, counts)
    }
  end

  private

  def summary(campaign, counts)
    {
      id: campaign.id,
      subject: campaign.subject,
      created_at: campaign.created_at.iso8601,
      recipients_count: status_count(counts, campaign, %w[queued sent failed]),
      sent_count: status_count(counts, campaign, %w[sent]),
      failed_count: status_count(counts, campaign, %w[failed]),
      queued_count: status_count(counts, campaign, %w[queued])
    }
  end

  def status_count(counts, campaign, statuses)
    statuses.sum { |status| counts[[ campaign.id, status ]].to_i }
  end

  def chart(campaigns, counts)
    return nil if campaigns.empty?

    {
      type: "bar", title: "メール通知の送信済み件数（直近）", unit: "件",
      labels: campaigns.reverse.map { |campaign| "##{campaign.id}" },
      values: campaigns.reverse.map { |campaign| status_count(counts, campaign, %w[sent]) }
    }
  end
end
