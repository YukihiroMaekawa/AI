# frozen_string_literal: true

require "rails_helper"

# 顧客ポイントの手動増減（顧客詳細画面のフォーム）。
# 残高増減・台帳記録は Customers::CustomerPoints が担い、ここは画面経路の
# 成否・リダイレクト・エラー表示と監査ログを確認する。
RSpec.describe "Customer point adjustments" do
  let(:customer) { customers(:cus_one) } # ポイント残高 91pt

  def post_adjustment(params)
    post customer_point_adjustment_path(customer), params: { point_adjustment: params }
  end

  it "increases the balance and records the adjustment with its reason" do
    expect {
      post_adjustment(direction: "increase", points: "100", reason: "キャンペーン特典")
    }.to change { PointTransaction.count }.by(1)

    expect(response).to redirect_to(customer_path(customer))
    expect(customer.reload.point_balance).to eq(191)
    transaction = customer.point_transactions.first
    expect(transaction.kind).to eq("manual_increase")
    expect(transaction.kind_label).to eq("手動追加")
    expect(transaction.points).to eq(100)
    expect(transaction.balance_after).to eq(191)
    expect(transaction.reason).to eq("キャンペーン特典")
    expect(transaction.order_number).to be_nil
  end

  it "decreases the balance down to zero" do
    post_adjustment(direction: "decrease", points: "91", reason: "誤付与の取消")

    expect(response).to redirect_to(customer_path(customer))
    expect(customer.reload.point_balance).to eq(0)
    transaction = customer.point_transactions.first
    expect(transaction.kind).to eq("manual_decrease")
    expect(transaction.kind_label).to eq("手動削減")
    expect(transaction.balance_after).to eq(0)
  end

  it "rejects a decrease exceeding the balance and shows the error" do
    expect {
      post_adjustment(direction: "decrease", points: "92")
    }.not_to change { PointTransaction.count }

    expect(response).to redirect_to(customer_path(customer))
    expect(customer.reload.point_balance).to eq(91)
    follow_redirect!
    errors = inertia_props.fetch("errors")
    expect(errors["base"]).to include("ポイント残高（91pt）を超える減算はできません")
  end

  it "rejects zero, negative and non-numeric points" do
    %w[0 -1 abc].each do |points|
      expect {
        post_adjustment(direction: "increase", points: points)
      }.not_to change { PointTransaction.count }
      expect(response).to redirect_to(customer_path(customer))
    end
    expect(customer.reload.point_balance).to eq(91)
  end

  it "rejects an unknown direction" do
    expect {
      post_adjustment(direction: "up", points: "10")
    }.not_to change { PointTransaction.count }
    expect(response).to redirect_to(customer_path(customer))
    expect(customer.reload.point_balance).to eq(91)
  end

  it "shows the manual adjustment in the customer detail history" do
    post_adjustment(direction: "increase", points: "100", reason: "キャンペーン特典")

    get customer_path(customer)
    transactions = inertia_props.fetch("customer").fetch("point_transactions")
    latest = transactions.first
    expect(latest["kind_label"]).to eq("手動追加")
    expect(latest["signed_points"]).to eq(100)
    expect(latest["balance_after"]).to eq(191)
    expect(latest["order_number"]).to be_nil
    expect(latest["reason"]).to eq("キャンペーン特典")
    # 既存の付与・利用も符号付きで渡る
    expect(transactions.map { |tx| tx["signed_points"] }).to eq([ 100, 1, -10 ])
  end

  it "records the adjustment in the audit log under the customers feature" do
    post_adjustment(direction: "increase", points: "100", reason: "キャンペーン特典")

    logs = AuditLog.where(feature: "customers")
    expect(logs.where(subject_type: "PointTransaction", action: "created")).to be_present
    balance_log = logs.where(subject_type: "Customer", subject_id: customer.id,
                             action: "updated").last
    expect(balance_log).to be_present
    expect(balance_log.field_changes["point_balance"]).to eq([ 91, 191 ])
  end

  it "returns 404 for an unknown customer" do
    post customer_point_adjustment_path(customer_id: 0),
         params: { point_adjustment: { direction: "increase", points: "10" } }
    expect(response).to have_http_status(:not_found)
  end
end
