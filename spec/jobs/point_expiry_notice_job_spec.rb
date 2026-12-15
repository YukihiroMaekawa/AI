# frozen_string_literal: true

require "rails_helper"

RSpec.describe PointExpiryNoticeJob do
  it "is registered in the GoodJob cron schedule as a daily job" do
    cron = Rails.application.config.good_job.cron
    entry = cron[:point_expiry_notice] || cron["point_expiry_notice"]

    expect(entry).to be_present
    expect(entry[:class]).to eq("PointExpiryNoticeJob")
    expect(entry[:cron]).to eq("0 9 * * *")
  end

  # 委譲検証: 通知自体は Customers::PointExpiryNotifier のspecで担保し、
  # ジョブは委譲と監査ログ記録だけを検証する
  it "delegates notification to Customers::PointExpiryNotifier and records the audit log" do
    notifier_class = class_double(Customers::PointExpiryNotifier)
    allow(notifier_class).to receive(:call).and_return(sent: 3, failed: 1, skipped: 2)
    allow(described_class).to receive(:notifier_class).and_return(notifier_class)

    expect { described_class.perform_now }
      .to change {
        AuditLog.where(channel: "batch", feature: "customers",
                       action: "notify_point_expiry").count
      }.by(1)

    expect(notifier_class).to have_received(:call)
    log = AuditLog.where(channel: "batch", action: "notify_point_expiry").last
    expect(log.subject_label).to eq("ポイント失効前通知")
    expect(log.details).to eq("sent" => 3, "failed" => 1, "skipped" => 2)
  end
end
