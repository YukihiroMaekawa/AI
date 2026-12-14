# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Customers CRUD" do
  it "index lists customers with point balances" do
    get customers_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("CUS-001")
    expect(response.body).to include("顧客A")
    expect(inertia_prop_values("customers", "point_balance")).to eq([ 91, 50 ])
    expect(inertia_prop_values("customers", "rank")).to eq([ 1, 1 ])
    expect(inertia_prop_values("customers", "point_rate_percent")).to eq([ 1, 1 ])
    expect(inertia_prop_values("customers", "cumulative_purchase_amount")).to eq([ 0, 0 ])
  end

  it "index filters by code and name" do
    get customers_path, params: { code: "002" }
    expect(inertia_prop_values("customers", "code")).to eq(%w[CUS-002])

    get customers_path, params: { name: "顧客A" }
    expect(inertia_prop_values("customers", "code")).to eq(%w[CUS-001])
  end

  it "show renders the customer with point transaction history" do
    get customer_path(customers(:cus_one))
    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("customers/show")
    customer = inertia_props.fetch("customer")
    expect(customer["point_balance"]).to eq(91)
    expect(customer["rank_label"]).to eq("ランク1")
    expect(customer["cumulative_purchase_amount"]).to eq(0)
    expect(customer["point_transactions"].map { |tx| tx["kind_label"] }).to eq(%w[付与 利用])
    expect(customer["point_transactions"].map { |tx| tx["order_number"] })
      .to eq(%w[ORD-2026-002 ORD-2026-001])
  end

  it "show renders point lots with expiring-soon flags" do
    customer_record = customers(:cus_one)
    customer_record.point_lots.create!(
      source_kind: "earned", granted_points: 91, remaining_points: 91,
      expires_on: Date.current + 10
    )

    get customer_path(customer_record)

    customer = inertia_props.fetch("customer")
    expect(customer["point_lots_total_count"]).to eq(1)
    expect(customer["expiring_soon_points"]).to eq(91)
    expect(customer["nearest_point_expires_on"]).to eq((Date.current + 10).iso8601)
    lot = customer["point_lots"].sole
    expect(lot["source_label"]).to eq("付与")
    expect(lot["remaining_points"]).to eq(91)
    expect(lot["expiring_soon"]).to be(true)
  end

  context "show with order and inquiry history" do
    before do
      order_lines(:ord_001_line).update!(unit_price: 1000, tax_rate: 10)
      orders(:ord_001).update_columns(created_at: 2.days.ago)
      orders(:ord_002).update_columns(created_at: 1.day.ago)
      inquiry = Inquiry.create!(subject: "配送状況の確認", customer_name: "顧客A",
                                category: "delivery", status: "in_progress",
                                order: orders(:ord_001))
      inquiry.inquiry_messages.create!(sender_type: "customer", body: "いつ届きますか")
      inquiry.inquiry_messages.create!(sender_type: "staff", body: "明日お届けします")
      Inquiry.create!(subject: "他人の問い合わせ", customer_name: "顧客B",
                      category: "other", order: orders(:ord_003))

      get customer_path(customers(:cus_one))
      @customer = inertia_props.fetch("customer")
    end

    it "lists the order history newest first" do
      expect(@customer["orders_total_count"]).to eq(2)
      expect(@customer["orders"].map { |order| order["order_number"] })
        .to eq(%w[ORD-2026-002 ORD-2026-001])
    end

    it "includes amounts, status and used points in the order history" do
      priced = @customer["orders"].find { |order| order["order_number"] == "ORD-2026-001" }
      # 税込3,300円 - 使用ポイント10pt（1pt = 1円）
      expect(priced["total_amount"]).to eq(3290)
      expect(priced["status_label"]).to eq("未出荷")
      expect(priced["used_points"]).to eq(10)
      unpriced = @customer["orders"].find { |order| order["order_number"] == "ORD-2026-002" }
      expect(unpriced["total_amount"]).to be_nil
    end

    it "includes only this customer's inquiries" do
      expect(@customer["inquiries_total_count"]).to eq(1)
      history = @customer["inquiries"].sole
      expect(history["subject"]).to eq("配送状況の確認")
      expect(history["order_number"]).to eq("ORD-2026-001")
    end

    it "includes the inquiry chat messages with staff flags" do
      history = @customer["inquiries"].sole
      expect(history["messages"].map { |message| message["body"] })
        .to eq(%w[いつ届きますか 明日お届けします])
      expect(history["messages"].map { |message| message["staff"] }).to eq([ false, true ])
    end
  end

  it "create customer with valid params and zero balance" do
    expect {
      post customers_path, params: { customer: {
        code: "CUS-100", name: "新規顧客", address: "東京都新宿区1-1",
        phone: "090-0000-9999", email: "new@example.com", point_balance: 999
      } }
    }.to change { Customer.count }.by(1)
    expect(response).to redirect_to(customers_path)
    # 残高はフォームから直接設定できない
    expect(Customer.find_by!(code: "CUS-100").point_balance).to eq(0)
  end

  it "create with duplicate code is rejected" do
    expect {
      post customers_path, params: { customer: { code: "CUS-001", name: "重複" } }
    }.not_to change { Customer.count }
  end

  it "update changes fields but not code or point balance" do
    customer = customers(:cus_one)
    patch customer_path(customer), params: { customer: {
      code: "CHANGED", name: "変更顧客", address: "変更住所",
      phone: "03-0000-0000", email: "changed@example.com", point_balance: 0
    } }
    expect(response).to redirect_to(customers_path)
    customer.reload
    expect(customer.code).to eq("CUS-001")
    expect(customer.name).to eq("変更顧客")
    expect(customer.point_balance).to eq(91)
  end

  it "destroy removes an unused customer" do
    customer = Customer.create!(code: "CUS-999", name: "未使用顧客")
    expect {
      delete customer_path(customer)
    }.to change { Customer.count }.by(-1)
    expect(response).to redirect_to(customers_path)
  end

  it "destroy is blocked while orders reference the customer" do
    expect {
      delete customer_path(customers(:cus_one))
    }.not_to change { Customer.count }
    expect(response).to redirect_to(customers_path)
  end

  it "audit log excludes personal fields from customer changes" do
    post customers_path, params: { customer: {
      code: "CUS-500", name: "監査顧客", address: "秘密の住所",
      phone: "090-1111-2222", email: "secret@example.com"
    } }
    log = AuditLog.where(feature: "customers", subject_type: "Customer").last
    expect(log).to be_present
    changes = log.field_changes.to_s
    expect(changes).not_to include("監査顧客")
    expect(changes).not_to include("秘密の住所")
    expect(changes).not_to include("090-1111-2222")
    expect(changes).not_to include("secret@example.com")
    expect(log.field_changes.keys).to include("code", "point_balance")
  end
end
