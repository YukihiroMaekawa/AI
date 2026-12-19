# frozen_string_literal: true

require "rails_helper"
require "tmpdir"

RSpec.describe Payments::ImportStorageClient do
  it "is disabled when neither local storage nor complete GCS settings are configured" do
    client = described_class.new(
      project_id: nil,
      bucket_name: nil,
      credentials_path: nil,
      local_dir: nil
    )

    expect(client).not_to be_enabled
    expect { client.files }.to raise_error(described_class::NotConfigured)
  end

  it "lists and reads CSV files from the local payment-method folders" do
    Dir.mktmpdir do |directory|
      folder = File.join(directory, "bank_transfer")
      FileUtils.mkdir_p(folder)
      File.write(File.join(folder, "receipts.csv"), "unique_key,order_number,amount,received_at\n")
      File.write(File.join(folder, "ignored.txt"), "not a CSV")
      FileUtils.mkdir_p(File.join(directory, "credit_card"))
      File.write(File.join(directory, "credit_card", "receipts.csv"), "ignored")
      client = described_class.new(local_dir: directory)

      expect(client.files.map(&:object_key)).to eq([ "bank_transfer/receipts.csv" ])
      expect(client.read("bank_transfer/receipts.csv")).to include("unique_key")
      expect { client.read("../outside.csv") }.to raise_error(ArgumentError)
    end
  end
end
