# frozen_string_literal: true

require "rails_helper"

RSpec.describe BatchRunsChannel, type: :channel do
  it "subscribes and streams batch run updates from the shared stream" do
    subscribe

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from("batch_runs")
  end
end
