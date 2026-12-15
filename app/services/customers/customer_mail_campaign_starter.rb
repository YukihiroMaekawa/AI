# frozen_string_literal: true

# 顧客メール通知の開始。campaign 保存・バッチ開始（ジョブ投入）・
# batch_run 紐付けを1トランザクションにし、途中で失敗して送信されない
# 孤児 campaign や、紐付け前にワーカーが拾う競合を防ぐ（GoodJob は
# 同一DB書き込みのためジョブはコミット後に見える）。
# 保存できなければ false、開始できれば true を返す。
class Customers::CustomerMailCampaignStarter
  def self.call(campaign)
    started = false
    CustomerMailCampaign.transaction do
      if campaign.save
        batch = BatchStarter.call(
          kind: "customer_mail",
          total_count: campaign.recipients_count,
          input: { customer_mail_campaign_id: campaign.id }
        )
        campaign.update!(batch_run: batch)
        started = true
      end
    end
    started
  end
end
