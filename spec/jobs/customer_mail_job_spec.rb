# frozen_string_literal: true

require "rails_helper"

RSpec.describe CustomerMailJob do
  def start_campaign(customers)
    campaign = CustomerMailCampaign.new(subject: "お知らせ", body: "本文です")
    customers.each do |customer|
      campaign.customer_mail_deliveries.build(customer: customer, email: customer.email)
    end
    campaign.save!
    batch = BatchStarter.call(
      kind: "customer_mail", job: described_class,
      input: { customer_mail_campaign_id: campaign.id }
    )
    # campaign.batch_run の紐付け前にワーカーが拾った状態を再現する。
    # ジョブは batch.input の campaign ID で引くため送信できる。
    [ campaign, batch ]
  end

  it "sends mail to each recipient and records sent status" do
    campaign, batch = start_campaign([ customers(:cus_one), customers(:cus_two) ])

    expect {
      described_class.perform_now(batch.id)
    }.to change { ActionMailer::Base.deliveries.size }.by(2)

    mails = ActionMailer::Base.deliveries.last(2)
    expect(mails.map(&:subject)).to eq(%w[お知らせ お知らせ])
    expect(mails.flat_map(&:to)).to contain_exactly(
      "customer-a@example.com", "customer-b@example.com"
    )
    expect(mails.first.text_part.body.decoded).to include("本文です")

    expect(campaign.customer_mail_deliveries.reload.map(&:status)).to eq(%w[sent sent])
    expect(campaign.customer_mail_deliveries.map(&:sent_at)).to all(be_present)
    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.total_count).to eq(2)
    expect(batch.success_count).to eq(2)
    expect(batch.failure_count).to eq(0)
  end

  it "records a failure per recipient and continues with the rest" do
    campaign, batch = start_campaign([ customers(:cus_one), customers(:cus_two) ])
    allow(CustomerMailer).to receive(:notification).and_call_original
    failing = campaign.customer_mail_deliveries.find_by!(customer: customers(:cus_one))
    allow(CustomerMailer).to receive(:notification).with(failing)
      .and_raise(StandardError, "送信エラー")

    described_class.perform_now(batch.id)

    expect(failing.reload.status).to eq("failed")
    expect(failing.error_message).to include("送信エラー")
    other = campaign.customer_mail_deliveries.find_by!(customer: customers(:cus_two))
    expect(other.reload.status).to eq("sent")
    batch.reload
    expect(batch.success_count).to eq(1)
    expect(batch.failure_count).to eq(1)
  end

  it "sends only to queued recipients and does not resend sent or failed ones" do
    third = Customer.create!(code: "CUS-THIRD", name: "顧客C", email: "customer-c@example.com")
    campaign, batch = start_campaign([ customers(:cus_one), customers(:cus_two), third ])
    sent = campaign.customer_mail_deliveries.find_by!(customer: customers(:cus_one))
    sent.mark_sent!
    failed = campaign.customer_mail_deliveries.find_by!(customer: customers(:cus_two))
    failed.mark_failed!(StandardError.new("前回の送信エラー"))

    expect {
      described_class.perform_now(batch.id)
    }.to change { ActionMailer::Base.deliveries.size }.by(1)

    expect(ActionMailer::Base.deliveries.last.to).to eq([ "customer-c@example.com" ])
    expect(sent.reload.status).to eq("sent")
    expect(failed.reload.status).to eq("failed")
    expect(failed.error_message).to include("前回の送信エラー")
    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(1)
    expect(batch.failure_count).to eq(0)
  end
end
