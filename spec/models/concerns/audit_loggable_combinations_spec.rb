# frozen_string_literal: true

require "rails_helper"

# 監査ログのモデル層捕捉（AuditLoggable）の複合条件（C2相当）:
# 文脈の経路 × 機能キーの解決元（入口／モデル表／フォールバック）×
# 操作キーの解決（文脈あり／なし）と、モデル固有の除外項目を固定する。
# 入口からの捕捉は audit_logs_spec / audit_log_capture_spec が担う。
RSpec.describe "AuditLoggable combinations" do
  before { AuditLog.delete_all }

  it "batch context takes the feature from the model map and the action from the context" do
    product = products(:one)

    AuditContext.set(channel: "batch", action: "execute") do
      product.update!(name: "バッチ経由の変更")
    end

    log = AuditLog.where(subject_type: "Product", subject_id: product.id).last
    expect(log).to be_present
    expect(log.channel).to eq("batch")
    expect(log.feature).to eq("products")
    expect(log.action).to eq("execute")
    expect(log.field_changes["name"]).to eq([ "商品A", "バッチ経由の変更" ])
  end

  it "falls back to the change type when the context has no action" do
    product = products(:one)

    AuditContext.set(channel: "batch") do
      product.update!(name: "操作キーなしの変更")
    end

    log = AuditLog.where(subject_type: "Product", subject_id: product.id).last
    expect(log.action).to eq("updated")
    expect(log.feature).to eq("products")
  end

  it "honors model-specific excluded attributes in the recorded changes" do
    product = products(:one)
    Product.audit_excluded_attributes(%w[category])
    begin
      AuditContext.set(channel: "screen", feature: "products", action: "update") do
        product.update!(name: "除外つき変更", category: "飲料")
      end
    ensure
      Product.instance_variable_set(:@audit_excluded_attributes, nil)
    end

    log = AuditLog.where(subject_type: "Product", subject_id: product.id).last
    expect(log.field_changes).to have_key("name")
    expect(log.field_changes).not_to have_key("category")
  end
end
