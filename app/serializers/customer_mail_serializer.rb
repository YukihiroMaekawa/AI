# frozen_string_literal: true

# メール通知画面用の表示整形。送信可否（メール登録の有無）や
# ステータスのラベルはサーバー側の判定結果を渡す。
class CustomerMailSerializer
  # セグメント候補の顧客1件（注文件数・最終注文日は集計値。
  # rank_info はまとめて求めたランク情報、省略時は1件ずつ求める）
  def self.candidate(customer, rank_info: nil)
    rank_info ||= Customers::CustomerRank.info_for(customer)
    {
      id: customer.id,
      code: customer.code,
      name: customer.name,
      email: customer.email || "",
      point_balance: customer.point_balance,
      rank: rank_info[:rank],
      rank_label: rank_info[:rank_label],
      orders_count: customer.orders_count.to_i,
      last_ordered_at: customer.last_ordered_at&.iso8601,
      # メール未登録の顧客は送信対象外（画面では選べない表示にする）
      mailable: customer.email.present?
    }
  end

  def initialize(campaign)
    @campaign = campaign
  end

  # 送信履歴一覧の1件
  def summary
    {
      id: @campaign.id,
      subject: @campaign.subject,
      recipients_count: @campaign.recipients_count,
      sent_count: @campaign.sent_count,
      batch_run_id: @campaign.batch_run_id,
      created_at: @campaign.created_at&.iso8601
    }
  end

  # 詳細（本文と顧客ごとの送信結果）
  def detail
    summary.merge(
      body: @campaign.body,
      deliveries: @campaign.customer_mail_deliveries.map { |delivery| serialize_delivery(delivery) }
    )
  end

  private

  def serialize_delivery(delivery)
    {
      id: delivery.id,
      customer_code: delivery.customer.code,
      customer_name: delivery.customer.name,
      email: delivery.email,
      status: delivery.status,
      status_label: delivery.status_label,
      sent_at: delivery.sent_at&.iso8601,
      error_message: delivery.error_message
    }
  end
end
