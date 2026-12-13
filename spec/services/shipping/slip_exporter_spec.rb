# frozen_string_literal: true

require "rails_helper"
require "tmpdir"

RSpec.describe Shipping::SlipExporter do
  it "exporting a run without boxes raises and does not mark the run exported" do
    run = PackingRun.create!

    expect {
      Shipping::SlipExporter.new(run, root_dir: Dir.mktmpdir).call
    }.to raise_error(Shipping::SlipExporter::ExportError)
    expect(run.reload.exported_at).to be_nil
  end
end
