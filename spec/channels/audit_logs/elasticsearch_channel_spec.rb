# frozen_string_literal: true

require "rails_helper"

RSpec.describe AuditLogs::ElasticsearchChannel, type: :channel do
  def user_with_screen(screen_key)
    role = Role.create!(name: "監査担当者")
    role.replace_permissions!(screen_key => ScreenCatalog.operation_keys)
    User.create!(email: "audit-channel@example.com", name: "監査担当者", role: role,
                 confirmed_at: Time.current, password: "password1234",
                 password_confirmation: "password1234")
  end

  def audit_log(feature:, channel: "screen", action: "updated", subject_label: "商品 A")
    AuditLog.create!(
      feature: feature, channel: channel, action: action, result: "success",
      subject_label: subject_label, field_changes: {}, details: {}
    )
  end

  before do
    ActionCable.server.pubsub.clear_messages(AuditLogs::ElasticsearchBroadcaster::STREAM)
  end

  it "streams matching audit logs using server-side filters" do
    log = audit_log(feature: "products")
    stub_connection current_user: user_with_screen("audit_logs_elasticsearch")

    subscribe(feature: "products", filter_channel: "screen")

    expect(subscription).to be_confirmed
    ActionCable.server.broadcast(AuditLogs::ElasticsearchBroadcaster::STREAM, id: log.id)

    expect(transmissions.last).to eq(log: AuditLogSerializer.summary(log))
  end

  it "does not transmit logs that do not match the selected filters" do
    log = audit_log(feature: "orders")
    stub_connection current_user: user_with_screen("audit_logs_elasticsearch")

    subscribe(feature: "products")
    ActionCable.server.broadcast(AuditLogs::ElasticsearchBroadcaster::STREAM, id: log.id)

    expect(transmissions).to be_empty
  end

  it "rejects users without Elasticsearch audit-log read permission" do
    stub_connection current_user: user_with_screen("audit_logs")

    subscribe

    expect(subscription).to be_rejected
  end
end
