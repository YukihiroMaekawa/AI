# frozen_string_literal: true

require "rails_helper"

# 監査ログ捕捉の複合条件（C2相当）: 変更行の有無 × 成功／失敗 × 経路
# （画面／API）× 読み取り系の書き込み操作の組み合わせを固定する。
# 基本の検証は audit_logs_spec が担う。
RSpec.describe "Audit log combinations" do
  include ApiKeyAuth

  it "records a read-like POST (inspection lookup) as a successful request row" do
    order = create_packed_order(
      order_number: "ORD-AUD-LOOK", product: products(:one), quantity: 25,
      recipient_name: "検品太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    box = order.shipment_boxes.first
    alloc = box.allocations.order(:id).first
    AuditLog.delete_all

    expect {
      post inspection_lookup_shipment_box_path(box), params: { slip_code: alloc.qr_payload }, as: :json
    }.to change { AuditLog.where(action: "lookup").count }.by(1)
    expect(response).to have_http_status(:success)

    log = AuditLog.where(action: "lookup").last
    expect(log.channel).to eq("screen")
    expect(log.feature).to eq("inspections")
    expect(log.result).to eq("success")
    expect(log.subject_type).to be_nil # 変更行ではなくリクエスト行
  end

  it "records an API validation failure as a failure request row with status 422" do
    expect {
      post api_v1_products_path, params: { code: "SKU-AUD-NG" },
           headers: auth_headers, as: :json
    }.to change { AuditLog.where(feature: "products").count }.by(1)
    expect(response).to have_http_status(:unprocessable_entity)

    log = AuditLog.where(feature: "products").last
    expect(log.channel).to eq("api")
    expect(log.action).to eq("create")
    expect(log.result).to eq("failure")
    expect(log.status_code).to eq(422)
    expect(log.subject_type).to be_nil
  end

  it "records a failed screen update (redirect with no changes) as a failure request row" do
    product = products(:one)
    AuditLog.delete_all

    expect {
      patch product_path(product), params: { product: { name: "" } }
    }.to change { AuditLog.where(feature: "products").count }.by(1)
    expect(response).to have_http_status(:redirect)
    expect(product.reload.name).to eq("商品A")

    log = AuditLog.where(feature: "products").last
    expect(log.channel).to eq("screen")
    expect(log.action).to eq("update")
    # ステータスは 302 でも、変更が永続化されなかった書き込みは失敗として残す
    expect(log.result).to eq("failure")
    expect(log.subject_type).to be_nil
  end
end
