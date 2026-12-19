# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::InquiryReplyDraftGenerator do
  let(:client) { instance_double(AiAssistant::GeminiClient, enabled?: true) }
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

  before do
    allow(client).to receive(:generate_content).and_return(
      { "candidates" => [ { "content" => { "parts" => [ { "text" => "返信文案です" } ] } } ] }
    )
  end

  it "returns the draft text without saving anything" do
    inquiry
    expect { described_class.call(inquiry: inquiry, client: client) }
      .not_to change { InquiryMessage.count }
    expect(described_class.call(inquiry: inquiry, client: client)).to eq("返信文案です")
  end

  it "passes inquiry and order facts but no contact or address" do
    described_class.call(inquiry: inquiry, client: client)

    expect(client).to have_received(:generate_content) do |contents:, system_instruction:, tools:|
      text = contents.dig(0, :parts, 0, :text)
      expect(tools).to eq([])
      expect(system_instruction).to include("JSONに無い事実")
      expect(text).to include("荷物が届きません")
      expect(text).to include("昨日届くはずの荷物が届いていません")
      expect(text).to include(orders(:ord_001).order_number)
      expect(text).not_to include("090-0000-0001")
      expect(text).not_to include(orders(:ord_001).recipient_address)
      expect(text).not_to include(orders(:ord_001).recipient_phone.to_s) if orders(:ord_001).recipient_phone.present?
    end
  end

  it "works without a related order" do
    inquiry.update!(order: nil)

    expect(described_class.call(inquiry: inquiry, client: client)).to eq("返信文案です")
    expect(client).to have_received(:generate_content) do |contents:, **|
      expect(contents.dig(0, :parts, 0, :text)).to include('"order": null')
    end
  end

  it "raises when Gemini returns no text" do
    allow(client).to receive(:generate_content).and_return({ "candidates" => [] })

    expect { described_class.call(inquiry: inquiry, client: client) }
      .to raise_error(AiAssistant::GeminiClient::Error, /下書きが返りませんでした/)
  end

  it "stops without an API key (fail-closed)" do
    client = AiAssistant::GeminiClient.new(api_key: nil)

    expect { described_class.call(inquiry: inquiry, client: client) }
      .to raise_error(AiAssistant::GeminiClient::Error, /GEMINI_API_KEY/)
  end
end
