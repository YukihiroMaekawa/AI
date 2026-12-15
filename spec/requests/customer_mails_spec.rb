# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Customer mails" do
  it "index lists segment candidates with mailable flags and history" do
    no_mail = Customer.create!(code: "CUS-900", name: "メール無し顧客")

    get customer_mails_path, params: { min_point_balance: "50" }
    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("customer_mails/index")
    expect(inertia_props.fetch("max_rank")).to eq(Customers::CustomerRank.ranks.max)
    expect(inertia_prop_values("candidates", "code")).to eq(%w[CUS-001 CUS-002])
    expect(inertia_prop_values("candidates", "mailable")).to eq([ true, true ])

    get customer_mails_path
    candidates = inertia_props.fetch("candidates")
    target = candidates.find { |c| c["code"] == no_mail.code }
    expect(target["mailable"]).to eq(false)
  end

  it "index caps candidates at the display limit and reports total and hidden counts" do
    # フィクスチャ2件＋103件で計105件（顧客コード順の先頭100件だけ表示）
    (3..105).each do |i|
      Customer.create!(code: format("CUS-%03d", i), name: "顧客#{i}",
                       email: "customer#{i}@example.com")
    end

    get customer_mails_path

    expect(response).to have_http_status(:success)
    candidates = inertia_props.fetch("candidates")
    expect(candidates.size).to eq(CustomerMailsController::CANDIDATES_LIMIT)
    expect(candidates.first["code"]).to eq("CUS-001")
    expect(candidates.last["code"]).to eq("CUS-100")
    expect(inertia_props.fetch("candidates_total")).to eq(105)
    expect(inertia_props.fetch("candidates_hidden_count")).to eq(5)
  end

  it "create starts a batch and records deliveries only for mailable customers" do
    no_mail = Customer.create!(code: "CUS-900", name: "メール無し顧客")

    expect {
      post customer_mails_path, params: {
        subject: "お得なお知らせ", body: "セール開催中です",
        customer_ids: [ customers(:cus_one).id, no_mail.id ],
        min_point_balance: "50"
      }
    }.to change { CustomerMailCampaign.count }.by(1)
      .and change { CustomerMailDelivery.count }.by(1)
      .and change { BatchRun.where(kind: "customer_mail").count }.by(1)

    campaign = CustomerMailCampaign.last
    expect(response).to redirect_to(customer_mail_path(campaign))
    expect(campaign.segment_conditions).to eq({ "min_point_balance" => 50 })
    expect(campaign.batch_run).to be_present
    delivery = campaign.customer_mail_deliveries.sole
    expect(delivery.customer).to eq(customers(:cus_one))
    expect(delivery.email).to eq("customer-a@example.com")
    expect(delivery.status).to eq("queued")
  end

  it "create rolls back the campaign when batch start fails" do
    allow(BatchStarter).to receive(:call).and_raise(StandardError, "投入失敗")

    expect {
      expect {
        post customer_mails_path, params: {
          subject: "件名", body: "本文",
          customer_ids: [ customers(:cus_one).id ]
        }
      }.to raise_error(StandardError, "投入失敗")
    }.not_to change { CustomerMailCampaign.count }
    expect(CustomerMailDelivery.count).to eq(0)
  end

  it "create without recipients is rejected" do
    expect {
      post customer_mails_path, params: { subject: "件名", body: "本文", customer_ids: [] }
    }.not_to change { CustomerMailCampaign.count }
    expect(response).to redirect_to(customer_mails_path)
  end

  it "create without subject or body is rejected" do
    expect {
      post customer_mails_path, params: {
        subject: "", body: "", customer_ids: [ customers(:cus_one).id ]
      }
    }.not_to change { CustomerMailCampaign.count }
  end

  it "show renders campaign detail with deliveries" do
    post customer_mails_path, params: {
      subject: "件名", body: "本文", customer_ids: [ customers(:cus_one).id ]
    }
    campaign = CustomerMailCampaign.last

    get customer_mail_path(campaign)
    expect(response).to have_http_status(:success)
    detail = inertia_props.fetch("campaign")
    expect(detail["subject"]).to eq("件名")
    expect(detail["deliveries"].map { |d| d["customer_code"] }).to eq(%w[CUS-001])
    expect(detail["deliveries"].map { |d| d["status_label"] }).to eq(%w[送信待ち])
  end

  it "audit log excludes subject, body and email from changes" do
    post customer_mails_path, params: {
      subject: "秘密の件名", body: "秘密の本文",
      customer_ids: [ customers(:cus_one).id ]
    }
    logs = AuditLog.where(feature: "customer_mails")
    expect(logs).to be_present
    changes = logs.flat_map { |log| log.field_changes.values.flatten }
    expect(changes).not_to include("秘密の件名", "秘密の本文", "customer-a@example.com")
  end

  it "customer with mail history cannot be destroyed" do
    post customer_mails_path, params: {
      subject: "件名", body: "本文", customer_ids: [ customers(:cus_one).id ]
    }
    expect {
      delete customer_path(customers(:cus_one))
    }.not_to change { Customer.count }
  end
end
