# frozen_string_literal: true

require "rails_helper"
require "tmpdir"

RSpec.describe SlipExporter do
  it "exporting a run without boxes raises and does not mark the run exported" do
    run = PackingRun.create!

    expect {
      SlipExporter.new(run, root_dir: Dir.mktmpdir).export!
    }.to raise_error(SlipExporter::ExportError)
    expect(run.reload.exported_at).to be_nil
  end
end
