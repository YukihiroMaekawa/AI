# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Inquiries" do
  def valid_params
    { inquiry: {
      subject: "荷物が届きません",
      customer_name: "山田太郎",
      customer_contact: "090-0000-0001",
      category: "delivery",
      related_order_number: "ORD-2026-001",
      body: "昨日届くはずの荷物が届いていません"
    } }
  end

  def create_inquiry!
    post inquiries_path, params: valid_params
    Inquiry.order(:id).last
  end

  it "create inquiry with first customer message and linked order" do
    expect {
      expect {
        post inquiries_path, params: valid_params
      }.to change { InquiryMessage.count }.by(1)
    }.to change { Inquiry.count }.by(1)

    inquiry = Inquiry.order(:id).last
    expect(response).to redirect_to(inquiry_path(inquiry))
    expect(inquiry).to be_unhandled
    expect(inquiry.order).to eq(orders(:ord_001))
    message = inquiry.inquiry_messages.first
    expect(message.sender_type).to eq("customer")
    expect(message.body).to eq("昨日届くはずの荷物が届いていません")
  end

  it "create inquiry from flat JSON body like the Inertia form sends" do
    post inquiries_path, params: valid_params[:inquiry], as: :json
    expect(response).to redirect_to(inquiry_path(Inquiry.order(:id).last))
  end

  it "rejects unknown related order number" do
    params = valid_params
    params[:inquiry][:related_order_number] = "ORD-XXXX"
    expect {
      post inquiries_path, params: params
    }.not_to change { Inquiry.count }
    expect(response).to redirect_to(new_inquiry_path)
  end

  it "rejects blank body" do
    params = valid_params
    params[:inquiry][:body] = ""
    expect {
      post inquiries_path, params: params
    }.not_to change { Inquiry.count }
    expect(response).to redirect_to(new_inquiry_path)
  end

  it "index lists inquiries with status label and unhandled count" do
    inquiry = create_inquiry!
    get inquiries_path
    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("inquiries/index")
    expect(inertia_prop_values("inquiries", "subject")).to eq([ inquiry.subject ])
    expect(inertia_prop_values("inquiries", "status_label")).to eq([ "未対応" ])
    expect(inertia_prop_values("inquiries", "order_number")).to eq([ "ORD-2026-001" ])
    expect(inertia_props.fetch("unhandled_count")).to eq(1)
  end

  it "index filters by status, category and keyword" do
    inquiry = create_inquiry!
    Inquiry.create!(subject: "商品の質問", customer_name: "佐藤花子", category: "product")

    get inquiries_path, params: { category: "product" }
    expect(inertia_prop_values("inquiries", "subject")).to eq([ "商品の質問" ])

    get inquiries_path, params: { keyword: "ORD-2026-001" }
    expect(inertia_prop_values("inquiries", "id")).to eq([ inquiry.id ])

    inquiry.start!
    get inquiries_path, params: { status: "unhandled" }
    expect(inertia_prop_values("inquiries", "subject")).to eq([ "商品の質問" ])
  end

  it "show displays thread messages in order with sender labels" do
    inquiry = create_inquiry!
    inquiry.inquiry_messages.create!(sender_type: "staff", body: "配送状況を確認します")

    get inquiry_path(inquiry)
    expect(inertia_component).to eq("inquiries/show")
    messages = inertia_props.fetch("inquiry").fetch("messages")
    expect(messages.map { |m| m.fetch("sender_label") }).to eq(%w[問い合わせ元 対応者])
    expect(messages.map { |m| m.fetch("body") })
      .to eq([ "昨日届くはずの荷物が届いていません", "配送状況を確認します" ])
  end

  it "adds a message to the thread" do
    inquiry = create_inquiry!
    expect {
      post inquiry_messages_path(inquiry),
           params: { inquiry_message: { sender_type: "staff", body: "本日お届け予定です" } }
    }.to change { inquiry.inquiry_messages.count }.by(1)
    expect(response).to redirect_to(inquiry_path(inquiry))
    expect(inquiry.inquiry_messages.last.sender_type).to eq("staff")
  end

  it "rejects blank message body" do
    inquiry = create_inquiry!
    expect {
      post inquiry_messages_path(inquiry),
           params: { inquiry_message: { sender_type: "staff", body: "" } }
    }.not_to change { InquiryMessage.count }
    expect(response).to redirect_to(inquiry_path(inquiry))
  end

  it "transitions status start -> complete -> reopen -> mark_unhandled" do
    inquiry = create_inquiry!

    post start_inquiry_path(inquiry)
    expect(inquiry.reload).to be_in_progress

    post complete_inquiry_path(inquiry)
    expect(inquiry.reload).to be_completed

    post reopen_inquiry_path(inquiry)
    expect(inquiry.reload).to be_in_progress

    post mark_unhandled_inquiry_path(inquiry)
    expect(inquiry.reload).to be_unhandled
  end

  it "rejects invalid transition with error" do
    inquiry = create_inquiry!
    post complete_inquiry_path(inquiry)
    expect(inquiry.reload).to be_unhandled
    expect(response).to redirect_to(inquiry_path(inquiry))
  end

  it "updates inquiry header and relinks order" do
    inquiry = create_inquiry!
    patch inquiry_path(inquiry), params: { inquiry: {
      subject: "荷物が破損していました", customer_name: "山田太郎",
      customer_contact: "090-0000-0001", category: "return_exchange",
      related_order_number: "ORD-2026-002"
    } }
    expect(response).to redirect_to(inquiry_path(inquiry))
    inquiry.reload
    expect(inquiry.subject).to eq("荷物が破損していました")
    expect(inquiry.category).to eq("return_exchange")
    expect(inquiry.order).to eq(orders(:ord_002))
  end

  it "records audit logs without subject or message body" do
    inquiry = create_inquiry!
    inquiry.inquiry_messages.create!(sender_type: "staff", body: "秘密の本文")

    logs = AuditLog.where(feature: "inquiries")
    expect(logs).to be_present
    expect(logs.map(&:field_changes).to_s).not_to include("荷物が届きません")
    expect(logs.map(&:field_changes).to_s).not_to include("秘密の本文")
  end
end
