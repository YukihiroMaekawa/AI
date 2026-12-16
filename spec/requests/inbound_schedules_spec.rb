# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Inbound schedules CRUD" do
  def valid_params
    { inbound_schedule: {
      schedule_number: "INB-2026-100",
      supplier_id: suppliers(:sup_one).id,
      warehouse_id: warehouses(:main).id,
      scheduled_date: "2026-12-20",
      lines: [ { product_variant_id: product_variants(:one).id, quantity: 2 } ]
    } }
  end

  it "index lists schedules with supplier name and status labels" do
    get inbound_schedules_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("INB-2026-001")
    expect(response.body).to include("INB-2026-002")
    expect(response.body).to include("仕入先A")
    expect(response.body).to include("予定")
    expect(response.body).to include("入庫済")
  end

  it "index flags overdue schedules with server-computed days overdue" do
    travel_to Time.zone.local(2026, 12, 20, 12, 0, 0) do
      # セッションは12時間で切れるため、移動先の時刻でログインし直す
      sign_in_as(create_admin_user)
      get inbound_schedules_path
      # 2026-12-20 時点で遅延は INB-2026-001（2026-12-15・予定）の5日だけ。
      # 入庫済の INB-2026-002 は予定日（12-18）を過ぎていても遅延にしない
      expect(response.body.scan('"overdue":true').size).to eq(1)
      expect(response.body).to include('"overdue":true,"days_overdue":5')
      expect(response.body).to include('"overdue":false,"days_overdue":null')
    end
  end

  it "index filters by schedule number, supplier, status and date range" do
    get inbound_schedules_path, params: { schedule_number: "001" }
    expect(inertia_prop_values("schedules", "schedule_number")).to eq(%w[INB-2026-001])

    get inbound_schedules_path, params: { supplier_id: suppliers(:sup_two).id }
    expect(inertia_prop_values("schedules", "schedule_number")).to eq(%w[INB-2026-002])

    get inbound_schedules_path, params: { status: "pending" }
    expect(inertia_prop_values("schedules", "schedule_number")).to eq(%w[INB-2026-001])

    get inbound_schedules_path, params: { scheduled_from: "2026-12-16", scheduled_to: "2026-12-31" }
    expect(inertia_prop_values("schedules", "schedule_number")).to eq(%w[INB-2026-002])
  end

  it "create schedule with valid params" do
    expect {
      expect {
        post inbound_schedules_path, params: valid_params
      }.to change { InboundScheduleLine.count }.by(1)
    }.to change { InboundSchedule.count }.by(1)
    expect(response).to redirect_to(inbound_schedules_path)
    schedule = InboundSchedule.find_by!(schedule_number: "INB-2026-100")
    expect(schedule.supplier).to eq(suppliers(:sup_one))
    expect(schedule.warehouse).to eq(warehouses(:main))
    expect(schedule).to be_pending
  end

  it "create schedule from flat JSON body like the Inertia form sends" do
    expect {
      post inbound_schedules_path, params: {
        schedule_number: "INB-2026-101",
        supplier_id: suppliers(:sup_one).id,
        warehouse_id: warehouses(:main).id,
        scheduled_date: "2026-12-20",
        lines: [ { product_variant_id: product_variants(:one).id, quantity: 2 } ]
      }, as: :json
    }.to change { InboundSchedule.count }.by(1)
    expect(response).to redirect_to(inbound_schedules_path)
  end

  it "create merges duplicate product lines" do
    params = valid_params
    params[:inbound_schedule][:lines] = [
      { product_variant_id: product_variants(:one).id, quantity: 2 },
      { product_variant_id: product_variants(:one).id, quantity: 3 }
    ]
    post inbound_schedules_path, params: params
    schedule = InboundSchedule.find_by!(schedule_number: "INB-2026-100")
    expect(schedule.inbound_schedule_lines.size).to eq(1)
    expect(schedule.total_quantity).to eq(5)
  end

  it "create with duplicate schedule number is rejected" do
    params = valid_params
    params[:inbound_schedule][:schedule_number] = "INB-2026-001"
    expect {
      post inbound_schedules_path, params: params
    }.not_to change { InboundSchedule.count }
  end

  it "create without lines is rejected" do
    params = valid_params
    params[:inbound_schedule][:lines] = [ { product_variant_id: "", quantity: 1 } ]
    expect {
      post inbound_schedules_path, params: params
    }.not_to change { InboundSchedule.count }
  end

  it "update changes fields and lines but not schedule number" do
    schedule = inbound_schedules(:inb_001)
    patch inbound_schedule_path(schedule), params: { inbound_schedule: {
      schedule_number: "CHANGED",
      supplier_id: suppliers(:sup_two).id,
      warehouse_id: warehouses(:sub).id,
      scheduled_date: "2026-12-25",
      lines: [ { product_variant_id: product_variants(:two).id, quantity: 9 } ]
    } }
    expect(response).to redirect_to(inbound_schedules_path)
    schedule.reload
    expect(schedule.schedule_number).to eq("INB-2026-001")
    expect(schedule.supplier).to eq(suppliers(:sup_two))
    expect(schedule.total_quantity).to eq(9)
    expect(schedule.inbound_schedule_lines.first.product_variant).to eq(product_variants(:two))
  end

  it "edit of a received schedule redirects to index" do
    get edit_inbound_schedule_path(inbound_schedules(:inb_002))
    expect(response).to redirect_to(inbound_schedules_path)
  end

  it "update of a received schedule is rejected" do
    schedule = inbound_schedules(:inb_002)
    patch inbound_schedule_path(schedule), params: { inbound_schedule: {
      supplier_id: suppliers(:sup_one).id,
      warehouse_id: warehouses(:main).id,
      scheduled_date: "2026-12-25",
      lines: [ { product_variant_id: product_variants(:two).id, quantity: 9 } ]
    } }
    schedule.reload
    expect(schedule.supplier).to eq(suppliers(:sup_two))
    expect(schedule.total_quantity).to eq(7)
  end

  it "destroy removes a pending schedule and its lines" do
    schedule = inbound_schedules(:inb_001)
    expect {
      expect {
        delete inbound_schedule_path(schedule)
      }.to change { InboundScheduleLine.count }.by(-2)
    }.to change { InboundSchedule.count }.by(-1)
    expect(response).to redirect_to(inbound_schedules_path)
  end

  it "destroy of a received schedule is blocked" do
    expect {
      delete inbound_schedule_path(inbound_schedules(:inb_002))
    }.not_to change { InboundSchedule.count }
    expect(response).to redirect_to(inbound_schedules_path)
  end
end
