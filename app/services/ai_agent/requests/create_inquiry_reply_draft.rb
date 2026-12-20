# frozen_string_literal: true

class AiAgent::Requests::CreateInquiryReplyDraft
  def self.call(request)
    raise AiAgent::Requests::InvalidRequest, "申請対象が問い合わせと一致しません" unless
      request.source_type == "Inquiry"

    inquiry = Inquiry.find(request.source_id)
    raise AiAgent::Requests::InvalidRequest, "対応済みの問い合わせです" unless inquiry.unhandled?

    category = request.payload.fetch("category")
    unless Inquiry::CATEGORIES.key?(category)
      raise AiAgent::Requests::InvalidRequest, "許可されていない問い合わせ分類です"
    end

    inquiry.update!(category: category)
    { record_type: "Inquiry", record_id: inquiry.id, reply_draft: request.body }
  end
end
