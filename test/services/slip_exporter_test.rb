# frozen_string_literal: true

require "test_helper"
require "tmpdir"

class SlipExporterTest < ActiveSupport::TestCase
  test "exporting a run without boxes raises and does not mark the run exported" do
    run = PackingRun.create!

    assert_raises(SlipExporter::ExportError) do
      SlipExporter.new(run, root_dir: Dir.mktmpdir).export!
    end
    assert_nil run.reload.exported_at
  end
end
