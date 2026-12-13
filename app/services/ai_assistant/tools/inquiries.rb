# frozen_string_literal: true

# 問い合わせの要約（ステータス別・分類別の件数と、未対応・対応中を
# 先頭にした直近の一覧。発言本文と連絡先は含めない）
class AiAssistant::Tools::Inquiries < AiAssistant::Tools::Base
  def self.definition
    {
      name: "inquiries",
      description: "問い合わせの要約（ステータス別・分類別の件数と直近の問い合わせ一覧）",
      parameters: {
        type: "OBJECT",
        properties: {
          status: { type: "STRING", description: status_description(Inquiry::STATUSES) },
          category: { type: "STRING", description: status_description(Inquiry::CATEGORIES) }
        }
      }
    }
  end

  def call
    status = args["status"]
    if (error = invalid_status_error(status, Inquiry::STATUSES))
      return error
    end
    category = args["category"]
    if category.present? && !Inquiry::CATEGORIES.key?(category)
      return { error: "不正な分類です: #{category}（指定できる値: #{Inquiry::CATEGORIES.keys.join(', ')}）" }
    end

    inquiries = Inquiry.filtered(status: status, category: category)
                       .includes(:order).in_list_order
                       .left_joins(:inquiry_messages)
                       .group("inquiries.id")
                       .select("inquiries.*, COUNT(inquiry_messages.id) AS messages_count_value")
    {
      unhandled_count: Inquiry.where(status: "unhandled").count,
      counts_by_status: label_counts(Inquiry::STATUSES, Inquiry.group(:status).count),
      counts_by_category: label_counts(Inquiry::CATEGORIES, Inquiry.group(:category).count),
      inquiries: inquiries.limit(LIMIT).map { |inquiry| summary(inquiry) }
    }
  end

  private

  # 件数をラベル名のキーにし、0件の区分も含めて返す
  def label_counts(labels, counts)
    labels.to_h { |value, label| [ label, counts[value] || 0 ] }
  end

  def summary(inquiry)
    {
      id: inquiry.id,
      subject: inquiry.subject,
      category_label: inquiry.category_label,
      status_label: inquiry.status_label,
      customer_name: inquiry.customer_name,
      related_order_number: inquiry.order&.order_number,
      message_count: inquiry.messages_count_value.to_i,
      created_at: inquiry.created_at.iso8601,
      updated_at: inquiry.updated_at.iso8601
    }
  end
end
