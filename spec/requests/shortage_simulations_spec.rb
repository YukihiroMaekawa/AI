# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Shortage simulations" do
  def create_run(trigger: "manual", executed_at: Time.current)
    batch = BatchRun.create!(kind: "shortage_simulation", total_count: 1)
    run = ShortageSimulationRun.create!(
      batch_run: batch, trigger: trigger, executed_at: executed_at,
      orders_count: 1, allocatable_count: 0, inbound_covered_count: 0, shortage_count: 1
    )
    run.results.create!(
      order_number: "ORD-SIM-REQ", delivery_date: Date.new(2026, 12, 20),
      status: "shortage",
      shortages: [ { "product_code" => "SIM-REQ", "product_name" => "商品SIM-REQ",
                     "required_quantity" => 5, "shortage_quantity" => 2 } ]
    )
    run
  end

  it "index shows the latest run with summary and results" do
    create_run(executed_at: 1.day.ago)
    create_run(executed_at: Time.current)

    get shortage_simulations_path

    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"shortage_simulations/index"')
    expect(response.body).to include("ORD-SIM-REQ")
    expect(response.body).to include("欠品")
    expect(response.body).to include("SIM-REQ")
  end

  it "index caps results at the display limit and reports total and hidden counts" do
    run = create_run
    # 既存の1件（2026-12-20）に加え、配送予定日の早い順に並ぶ104件を作る
    (0...104).each do |i|
      run.results.create!(
        order_number: format("ORD-SIM-%03d", i),
        delivery_date: Date.new(2026, 1, 1) + i,
        status: "allocatable", shortages: []
      )
    end

    get shortage_simulations_path

    expect(response).to have_http_status(:success)
    results = inertia_props.fetch("results")
    expect(results.size).to eq(ShortageSimulationsController::RESULTS_LIMIT)
    expect(results.first["order_number"]).to eq("ORD-SIM-000")
    expect(results.last["order_number"]).to eq("ORD-SIM-099")
    expect(inertia_props.fetch("results_total")).to eq(105)
    expect(inertia_props.fetch("results_hidden_count")).to eq(5)
  end

  it "index reports zero hidden count when results are within the limit" do
    create_run

    get shortage_simulations_path

    expect(inertia_props.fetch("results").size).to eq(1)
    expect(inertia_props.fetch("results_total")).to eq(1)
    expect(inertia_props.fetch("results_hidden_count")).to eq(0)
  end

  it "index can select a past run from the history" do
    old_run = create_run(executed_at: 1.day.ago)
    create_run(executed_at: Time.current)

    get shortage_simulations_path, params: { run_id: old_run.id }

    expect(response).to have_http_status(:success)
    expect(response.body).to include(%("id":#{old_run.id}))
  end

  it "index works before any run exists" do
    get shortage_simulations_path

    expect(response).to have_http_status(:success)
    expect(response.body).to include('"run":null')
  end

  it "create starts a manual batch and redirects back" do
    expect { post shortage_simulations_path }
      .to change { BatchRun.where(kind: "shortage_simulation").count }.by(1)

    expect(response).to redirect_to(shortage_simulations_path)
    expect(BatchRun.where(kind: "shortage_simulation").last.input["trigger"]).to eq("manual")
  end

  it "records audit logs for viewing and manual execution" do
    get shortage_simulations_path
    post shortage_simulations_path

    features = AuditLog.where(feature: "shortage_simulations").pluck(:action)
    # 閲覧はリクエスト行（index）、手動実行はバッチ作成の変更行（created）
    expect(features).to include("index", "created")
  end
end
