# frozen_string_literal: true

require "rails_helper"

RSpec.describe ShortageSimulationJob do
  it "runs the simulation, persists results and finishes the batch with a summary" do
    data = create_stocked_product(code: "SIM-JOB", quantity: 5)
    create_order_with_line(order_number: "ORD-SIM-JOB", product: data[:product], quantity: 3)
    batch = BatchRun.create!(kind: "shortage_simulation", total_count: 1,
                             input: { "trigger" => "manual" })

    described_class.perform_now(batch.id)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.details.first["reason"]).to include("対象")
    run = ShortageSimulationRun.find_by!(batch_run: batch)
    expect(batch.success_count).to eq(run.orders_count)
    expect(run.trigger).to eq("manual")
    expect(run.results.find_by(order_number: "ORD-SIM-JOB").status).to eq("allocatable")
  end

  it "records the auto trigger from the batch input" do
    batch = BatchRun.create!(kind: "shortage_simulation", total_count: 0,
                             input: { "trigger" => "auto" })

    described_class.perform_now(batch.id)

    expect(ShortageSimulationRun.find_by!(batch_run: batch).trigger).to eq("auto")
  end
end

RSpec.describe ShortageSimulationScheduleJob do
  it "starts a shortage simulation batch with the auto trigger" do
    expect { described_class.perform_now }
      .to change { BatchRun.where(kind: "shortage_simulation").count }.by(1)

    batch = BatchRun.where(kind: "shortage_simulation").last
    expect(batch.input["trigger"]).to eq("auto")
    expect(batch.total_count).to eq(Order.pending.count)
  end

  it "is registered in the GoodJob cron schedule as a daily job after the expired stock job" do
    cron = Rails.application.config.good_job.cron
    entry = cron[:shortage_simulation] || cron["shortage_simulation"]

    expect(entry).to be_present
    expect(entry[:class]).to eq("ShortageSimulationScheduleJob")
    expect(entry[:cron]).to eq("0 4 * * *")
  end
end
