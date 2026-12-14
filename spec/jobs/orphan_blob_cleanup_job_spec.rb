# frozen_string_literal: true

require "rails_helper"

RSpec.describe OrphanBlobCleanupJob do
  it "is registered in the GoodJob cron schedule as a daily job" do
    cron = Rails.application.config.good_job.cron
    entry = cron[:orphan_blob_cleanup] || cron["orphan_blob_cleanup"]

    expect(entry).to be_present
    expect(entry[:class]).to eq("OrphanBlobCleanupJob")
    expect(entry[:cron]).to eq("0 1 * * *")
  end

  # 委譲検証: 掃除自体は OrphanBlobCleaner のspecで担保し、ジョブは
  # 委譲と監査ログ記録だけを検証する
  it "delegates cleanup to OrphanBlobCleaner and records the audit log" do
    cleaner_class = class_double(OrphanBlobCleaner)
    allow(cleaner_class).to receive(:call).and_return(3)
    allow(described_class).to receive(:cleaner_class).and_return(cleaner_class)

    expect { described_class.perform_now }
      .to change { AuditLog.where(action: "cleanup_orphan_blobs").count }.by(1)
    expect(cleaner_class).to have_received(:call)
    log = AuditLog.where(action: "cleanup_orphan_blobs").sole
    expect(log.details["deleted_blob_count"]).to eq(3)
  end
end
