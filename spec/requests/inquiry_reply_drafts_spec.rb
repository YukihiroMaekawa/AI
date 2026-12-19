# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Inquiry reply drafts" do
  around do |example|
    original_key = ENV["GEMINI_API_KEY"]
    example.run
  ensure
    original_key ? ENV["GEMINI_API_KEY"] = original_key : ENV.delete("GEMINI_API_KEY")
  end

  let(:inquiry) do
    inquiry = Inquiry.create!(
      subject: "荷物が届きません", customer_name: "山田太郎",
      customer_contact: "090-0000-0001", category: "delivery",
      order: orders(:ord_001)
    )
    inquiry.inquiry_messages.create!(sender_type: "customer",
                                     body: "昨日届くはずの荷物が届いていません")
    inquiry
  end

  it "returns the draft as JSON and records an audit log without the body" do
    ENV["GEMINI_API_KEY"] = "test-key"
    allow(AiAssistant::InquiryReplyDraftGenerator).to receive(:call).and_return("返信文案です")
    inquiry

    expect {
      post inquiry_reply_draft_path(inquiry), as: :json
    }.not_to change { InquiryMessage.count }

    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to eq("draft" => "返信文案です")
    expect(AiAssistant::InquiryReplyDraftGenerator).to have_received(:call)
    audit = AuditLog.where(feature: "inquiries", action: "create_draft").last
    expect(audit).to be_present
    expect(audit.result).to eq("success")
    expect(audit.details.to_s).not_to include("返信文案です")
  end

  it "does not generate a draft without an API key (fail-closed)" do
    ENV.delete("GEMINI_API_KEY")

    post inquiry_reply_draft_path(inquiry), as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch("error")).to include("GEMINI_API_KEY")
    audit = AuditLog.where(feature: "inquiries", action: "create_draft").last
    expect(audit.result).to eq("failure")
  end

  it "requires create permission on the inquiries screen" do
    ENV["GEMINI_API_KEY"] = "test-key"
    sign_in_as(create_user_with_screens(%w[inquiries], email: "inquiry-read@example.com",
                                        role_name: "問い合わせ参照", operations: %w[read]))

    post inquiry_reply_draft_path(inquiry), as: :json

    expect(response).to have_http_status(:forbidden)
  end

  it "show page exposes whether draft generation is enabled" do
    ENV.delete("GEMINI_API_KEY")

    get inquiry_path(inquiry)

    expect(response).to have_http_status(:success)
    expect(inertia_props.fetch("reply_draft_enabled")).to be(false)
  end
end
