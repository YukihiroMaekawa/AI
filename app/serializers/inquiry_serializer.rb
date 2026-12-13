# frozen_string_literal: true

# 問い合わせの基本情報を各画面共通の形に整える。
# ステータス・分類のラベルと操作可否の判定はサーバー側（モデル）の
# 結果を渡す（フロントは表示に徹する）。
class InquirySerializer
  def initialize(inquiry)
    @inquiry = inquiry
  end

  def base
    {
      id: @inquiry.id,
      subject: @inquiry.subject,
      customer_name: @inquiry.customer_name,
      customer_contact: @inquiry.customer_contact,
      category: @inquiry.category,
      category_label: @inquiry.category_label,
      status: @inquiry.status,
      status_label: @inquiry.status_label,
      order_id: @inquiry.order_id,
      order_number: @inquiry.order&.order_number,
      related_order_number: @inquiry.related_order_number || "",
      received_at: @inquiry.created_at&.iso8601,
      updated_at: @inquiry.updated_at&.iso8601,
      # 操作可否はサーバー側の判定結果を渡す
      startable: @inquiry.startable?,
      completable: @inquiry.completable?,
      returnable_to_unhandled: @inquiry.returnable_to_unhandled?,
      reopenable: @inquiry.reopenable?
    }
  end

  # チャット形式のスレッド（古い順）
  def messages
    @inquiry.inquiry_messages.map { |message|
      {
        id: message.id,
        sender_type: message.sender_type,
        sender_label: message.sender_label,
        # 吹き出しの左右・色分けはサーバー側の判定結果で渡す
        staff: message.staff?,
        body: message.body,
        created_at: message.created_at&.iso8601
      }
    }
  end

  def with_messages
    base.merge(messages: messages)
  end
end
