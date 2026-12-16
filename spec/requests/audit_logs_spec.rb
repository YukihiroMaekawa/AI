# frozen_string_literal: true

require "rails_helper"

# 監査ログの捕捉（画面・API）と閲覧画面の検証。
# 記録の仕組みは AuditLogging（コントローラ層）＋ AuditLoggable（モデル層）で、
# ここでは実際の入口から「いつ・どの経路で・何が・結果」が残ることを確認する。
RSpec.describe "Audit logs" do
  include ApiKeyAuth

  def logs_for(feature)
    AuditLog.where(feature: feature)
  end

  describe "screen requests" do
    it "records a read (index) with channel, feature, action and IP" do
      expect {
        get products_path, env: { "REMOTE_ADDR" => "203.0.113.9" }
      }.to change { logs_for("products").count }.by(1)

      log = logs_for("products").last
      expect(log.channel).to eq("screen")
      expect(log.action).to eq("index")
      expect(log.result).to eq("success")
      expect(log.ip_address).to eq("203.0.113.9")
      expect(log.http_method).to eq("GET")
      expect(log.path).to eq("/products")
      expect(log.status_code).to eq(200)
    end

    it "records a create as change rows for product, variant and registry" do
      expect {
        post products_path, params: { product: {
          code: "SKU-AUDIT-1", name: "監査商品",
          product_variants_attributes: [ {
            sales_code: "SKU-AUDIT-1", sku: "SKU-AUDIT-1",
            product_registry_attributes: { category: "食品", weight_grams: 100,
                                           packing_type: "small" }
          } ]
        } }
      }.to change { logs_for("products").count }.by(3)

      log = logs_for("products").where(subject_type: "Product").last
      expect(log.action).to eq("created")
      expect(log.result).to eq("success")
      expect(log.subject_type).to eq("Product")
      expect(log.subject_label).to eq("商品 SKU-AUDIT-1")
      expect(log.field_changes["name"]).to eq([ nil, "監査商品" ])
      expect(log.field_changes["code"]).to eq([ nil, "SKU-AUDIT-1" ])
      # タイムスタンプは変更内容に含めない
      expect(log.field_changes).not_to have_key("created_at")
      expect(log.field_changes).not_to have_key("updated_at")
    end

    it "records an update with before and after values" do
      product = products(:one)
      patch product_path(product), params: { product: { name: "商品A改" } }

      log = logs_for("products").where(action: "updated").last
      expect(log.subject_id).to eq(product.id)
      expect(log.field_changes["name"]).to eq([ "商品A", "商品A改" ])
    end

    it "records a failed create (validation error) as a failure request row" do
      expect {
        post products_path, params: { product: {
          code: "", name: "",
          product_variants_attributes: [ {
            sales_code: "", sku: "",
            product_registry_attributes: { category: "", weight_grams: "",
                                           packing_type: "small" }
          } ]
        } }
      }.to change { logs_for("products").count }.by(1)

      log = logs_for("products").last
      expect(log.action).to eq("create")
      expect(log.result).to eq("failure")
      expect(log.subject_type).to be_nil
    end

    it "records a destroy with the subject label snapshot and before values" do
      product = create_product(code: "SKU-AUDIT-DEL", name: "削除対象", category: "食品",
                               weight_grams: 100, packing_type: "small").product
      AuditLog.delete_all

      delete product_path(product)

      log = logs_for("products").where(action: "deleted", subject_type: "Product").last
      expect(log).to be_present
      expect(log.subject_type).to eq("Product")
      expect(log.subject_id).to eq(product.id)
      expect(log.subject_label).to eq("商品 SKU-AUDIT-DEL")
      expect(log.field_changes["name"]).to eq([ "削除対象", nil ])
    end

    it "does not record the audit log screen itself" do
      expect { get audit_logs_path }.not_to change { AuditLog.count }
      expect(response).to have_http_status(:success)
    end
  end

  describe "API requests" do
    it "records an API create with channel api" do
      post api_v1_products_path, params: {
        code: "SKU-AUDIT-API", name: "API商品",
        variants: [ { sales_code: "SKU-AUDIT-API", sku: "SKU-AUDIT-API",
                      category: "食品", weight_grams: 100, packing_type: "small" } ]
      }, headers: auth_headers, as: :json
      expect(response).to have_http_status(:created)

      log = logs_for("products").where(subject_type: "Product").last
      expect(log.channel).to eq("api")
      expect(log.action).to eq("created")
      expect(log.result).to eq("success")
      expect(log.subject_label).to eq("商品 SKU-AUDIT-API")
    end

    it "records an unauthorized API request as a failure with status 401" do
      expect {
        post api_v1_products_path, params: { code: "SKU-NG" }, as: :json
      }.to change { logs_for("products").count }.by(1)
      expect(response).to have_http_status(:unauthorized)

      log = logs_for("products").last
      expect(log.channel).to eq("api")
      expect(log.result).to eq("failure")
      expect(log.status_code).to eq(401)
    end
  end

  describe "sensitive values" do
    it "never records the webhook secret in changes" do
      post webhooks_path, params: { webhook: {
        name: "監査テスト", url: "https://example.com/hook", enabled: true,
        events: %w[product.created]
      } }
      webhook = Webhook.find_by(name: "監査テスト")

      log = AuditLog.where(feature: "webhooks", subject_type: "Webhook").last
      expect(log).to be_present
      expect(log.field_changes).not_to have_key("secret")
      expect(log.field_changes.values.flatten).not_to include(webhook.secret)
    end

    it "records secret regeneration as an operation without the secret value" do
      webhook = Webhook.create!(name: "再発行テスト", url: "https://example.com/hook", events: [])
      old_secret = webhook.secret
      AuditLog.delete_all

      post regenerate_secret_webhook_path(webhook)

      log = AuditLog.where(feature: "webhooks").last
      expect(log.action).to eq("regenerate_secret")
      expect(log.result).to eq("success")
      expect(log.field_changes).not_to have_key("secret")
      expect(log.field_changes.values.flatten).not_to include(old_secret)
      expect(log.field_changes.values.flatten).not_to include(webhook.reload.secret)
    end
  end

  describe "index filtering" do
    before do
      AuditLog.record!(channel: "screen", feature: "products", action: "create",
                       ip_address: "192.0.2.1")
      AuditLog.record!(channel: "api", feature: "orders", action: "update",
                       ip_address: "192.0.2.2")
      old = AuditLog.record!(channel: "screen", feature: "orders", action: "destroy",
                              ip_address: "192.0.2.3")
      old.update_column(:created_at, 10.days.ago)
    end

    it "shows all logs with labels by default" do
      get audit_logs_path
      expect(inertia_component).to eq("audit_logs/index")
      expect(inertia_prop_values("logs", "feature_label")).to include("商品", "注文")
    end

    # 件数ではなく IP（レコードごとの目印）の有無で照合する
    it "filters by feature" do
      get audit_logs_path, params: { feature: "products" }
      expect(inertia_prop_values("logs", "ip_address")).to include("192.0.2.1")
      expect(inertia_prop_values("logs", "ip_address")).not_to include("192.0.2.2", "192.0.2.3")
    end

    it "filters by channel" do
      get audit_logs_path, params: { channel: "api" }
      expect(inertia_prop_values("logs", "ip_address")).to include("192.0.2.2")
      expect(inertia_prop_values("logs", "ip_address")).not_to include("192.0.2.1", "192.0.2.3")
    end

    it "filters by date range" do
      get audit_logs_path, params: { date_from: Date.current.to_s, date_to: Date.current.to_s }
      expect(inertia_prop_values("logs", "ip_address")).to include("192.0.2.1", "192.0.2.2")
      expect(inertia_prop_values("logs", "ip_address")).not_to include("192.0.2.3")
    end
  end
end
