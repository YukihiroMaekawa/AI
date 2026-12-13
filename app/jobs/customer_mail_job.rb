# frozen_string_literal: true

# 顧客メール通知の送信ジョブ。配信単位の送信履歴を1件ずつ送り、
# 結果（送信済み／失敗と理由）を履歴とバッチ詳細に残す。
# 1件の送信失敗では止めず、その顧客だけ失敗として記録して続ける。
class CustomerMailJob < ApplicationJob
  queue_as :default

  private

  def run_batch(batch)
    campaign = CustomerMailCampaign.find_by!(batch_run: batch)
    deliveries = campaign.customer_mail_deliveries.includes(:customer).order(:id)
    details, success, failure = collect_results(
      deliveries,
      rescue_classes: [ StandardError ],
      label: ->(delivery) { delivery.customer.code }
    ) do |delivery|
      CustomerMailer.notification(delivery).deliver_now
      delivery.mark_sent!
      nil
    rescue => e
      delivery.mark_failed!(e)
      raise
    end

    batch.finish!(success_count: success, failure_count: failure, details: details)
  end
end
