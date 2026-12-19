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
    expect(batch.total_count).to eq(run.orders_count)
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

  # 委譲検証: 判定自体は Orders::ShortageSimulator のspecで担保し、ジョブは
  # trigger の受け渡しとサマリー集計だけを検証する
  it "delegates simulation to Orders::ShortageSimulator and summarizes the run" do
    batch = BatchRun.create!(kind: "shortage_simulation", total_count: 4,
                             input: { "trigger" => "manual" })
    run = instance_double(ShortageSimulationRun, orders_count: 4, allocatable_count: 2,
                          inbound_covered_count: 1, shortage_count: 1)
    simulator = instance_double(Orders::ShortageSimulator)
    allow(simulator).to receive(:call).and_return(run)
    simulator_class = class_double(Orders::ShortageSimulator)
    allow(simulator_class).to receive(:new).and_return(simulator)
    allow(described_class).to receive(:simulator_class).and_return(simulator_class)

    described_class.perform_now(batch.id)

    expect(simulator).to have_received(:call).with(batch_run: batch, trigger: "manual")
    batch.reload
    expect(batch.success_count).to eq(4)
    expect(batch.details.first["reason"])
      .to eq("対象4件: 引当可能2件 / 入庫予定で賄える1件 / 欠品1件")
  end
end

RSpec.describe ShortageSimulationScheduleJob do
  it "starts a shortage simulation batch with the auto trigger" do
    original_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    begin
      expect { described_class.perform_now }
        .to change { BatchRun.where(kind: "shortage_simulation").count }.by(1)
        .and have_enqueued_job(ShortageSimulationJob)
    ensure
      ActiveJob::Base.queue_adapter = original_adapter
    end

    batch = BatchRun.where(kind: "shortage_simulation").last
    expect(batch.input["trigger"]).to eq("auto")
    expect(batch.total_count).to be_nil
  end

  it "is registered in the GoodJob cron schedule as a daily job after the expired stock job" do
    cron = Rails.application.config.good_job.cron
    entry = cron[:shortage_simulation] || cron["shortage_simulation"]

    expect(entry).to be_present
    expect(entry[:class]).to eq("ShortageSimulationScheduleJob")
    expect(entry[:cron]).to eq("0 4 * * *")
  end
end
