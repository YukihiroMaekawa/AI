# frozen_string_literal: true

require "rails_helper"

# Webhook の入庫予定・仕入先イベントの発火テスト。
# CRUD は WebhookNotifiable（モデルコールバック）、入庫確定・入庫取消は
# InboundReceiver からの明示発火で、全経路（画面・API・CSV取込）から
# 発火することを実際の入口で検証する。
RSpec.describe "Webhook inbound and supplier events" do
  include ApiKeyAuth

  def deliveries(event)
    WebhookDelivery.where(event: event)
  end

  def line_of(schedule, product)
    schedule.inbound_schedule_lines.find_by!(product: product)
  end

  # ---- 仕入先（画面） ----

  it "creating a supplier from the screen fires supplier.created" do
    create_webhook(%w[supplier.created])

    expect {
      post suppliers_path, params: { supplier: { code: "SUP-900", name: "新規仕入先" } }
    }.to change { deliveries("supplier.created").count }.by(1)
    delivery = deliveries("supplier.created").last
    expect(delivery.payload.dig("data", "code")).to eq("SUP-900")
    expect(delivery.subject_label).to eq("仕入先 SUP-900")
  end

  it "updating a supplier from the screen fires supplier.updated" do
    create_webhook(%w[supplier.updated])
    supplier = Supplier.create!(code: "SUP-901", name: "更新前")

    expect {
      patch supplier_path(supplier), params: { supplier: { name: "更新後" } }
    }.to change { deliveries("supplier.updated").count }.by(1)
    expect(deliveries("supplier.updated").last.payload.dig("data", "name")).to eq("更新後")
  end

  it "deleting a supplier from the screen fires supplier.deleted with the pre-delete data" do
    create_webhook(%w[supplier.deleted])
    supplier = Supplier.create!(code: "SUP-902", name: "削除対象")

    expect {
      delete supplier_path(supplier)
    }.to change { deliveries("supplier.deleted").count }.by(1)
    delivery = deliveries("supplier.deleted").last
    expect(delivery.payload.dig("data", "code")).to eq("SUP-902")
    expect(delivery.payload.dig("data", "name")).to eq("削除対象")
  end

  # ---- 仕入先（API） ----

  it "creating a supplier via the API fires supplier.created" do
    create_webhook(%w[supplier.created])

    expect {
      post api_v1_suppliers_path,
           params: { code: "SUP-903", name: "API仕入先" }, headers: auth_headers, as: :json
    }.to change { deliveries("supplier.created").count }.by(1)
    expect(response).to have_http_status(:created)
    expect(deliveries("supplier.created").last.payload.dig("data", "code")).to eq("SUP-903")
  end

  # ---- 入庫予定 CRUD（画面） ----

  it "creating an inbound schedule from the screen fires inbound_schedule.created" do
    create_webhook(%w[inbound_schedule.created])

    expect {
      post inbound_schedules_path, params: { inbound_schedule: {
        schedule_number: "INB-WH-001",
        supplier_id: suppliers(:sup_one).id,
        warehouse_id: warehouses(:main).id,
        scheduled_date: "2026-12-20",
        lines: [ { product_id: products(:one).id, quantity: 2 } ]
      } }
    }.to change { deliveries("inbound_schedule.created").count }.by(1)
    delivery = deliveries("inbound_schedule.created").last
    expect(delivery.payload.dig("data", "schedule_number")).to eq("INB-WH-001")
    expect(delivery.payload.dig("data", "supplier_code")).to eq("SUP-001")
    expect(delivery.subject_label).to eq("入庫予定 INB-WH-001")
  end

  it "updating an inbound schedule header from the screen fires inbound_schedule.updated" do
    create_webhook(%w[inbound_schedule.updated])
    schedule = inbound_schedules(:inb_001)

    expect {
      patch inbound_schedule_path(schedule), params: { inbound_schedule: {
        scheduled_date: "2026-12-25",
        lines: schedule.inbound_schedule_lines.map { |l| { product_id: l.product_id, quantity: l.quantity } }
      } }
    }.to change { deliveries("inbound_schedule.updated").count }.by(1)
    expect(deliveries("inbound_schedule.updated").last.payload.dig("data", "scheduled_date"))
      .to eq("2026-12-25")
  end

  it "changing only the lines of an inbound schedule fires inbound_schedule.updated" do
    create_webhook(%w[inbound_schedule.updated])
    schedule = inbound_schedules(:inb_001)

    expect {
      patch inbound_schedule_path(schedule), params: { inbound_schedule: {
        lines: [ { product_id: products(:one).id, quantity: 99 } ]
      } }
    }.to change { deliveries("inbound_schedule.updated").count }.by(1)
    lines = deliveries("inbound_schedule.updated").last.payload.dig("data", "lines")
    expect(lines.map { |l| l["quantity"] }).to eq([ 99 ])
  end

  it "deleting an inbound schedule from the screen fires inbound_schedule.deleted" do
    create_webhook(%w[inbound_schedule.deleted])

    expect {
      delete inbound_schedule_path(inbound_schedules(:inb_001))
    }.to change { deliveries("inbound_schedule.deleted").count }.by(1)
    delivery = deliveries("inbound_schedule.deleted").last
    expect(delivery.payload.dig("data", "schedule_number")).to eq("INB-2026-001")
    expect(delivery.payload.dig("data", "lines").size).to eq(2)
  end

  # ---- 入庫予定 CRUD（API・CSV） ----

  it "creating an inbound schedule via the API fires inbound_schedule.created" do
    create_webhook(%w[inbound_schedule.created])

    expect {
      post api_v1_inbound_schedules_path,
           params: {
             schedule_number: "INB-WH-002", supplier_code: "SUP-001", warehouse_code: "MAIN",
             scheduled_date: "2026-12-25", lines: [ { product_code: "SKU-001", quantity: 2 } ]
           },
           headers: auth_headers, as: :json
    }.to change { deliveries("inbound_schedule.created").count }.by(1)
    expect(response).to have_http_status(:created)
    expect(deliveries("inbound_schedule.created").last.payload.dig("data", "schedule_number"))
      .to eq("INB-WH-002")
  end

  it "importing inbound schedules via CSV fires inbound_schedule.created for each schedule" do
    create_webhook(%w[inbound_schedule.created])
    file = Rack::Test::UploadedFile.new(
      Rails.root.join("spec/fixtures/files/inbound_schedules.csv"), "text/csv"
    )

    post import_inbound_schedules_path, params: { file: file }
    batch = BatchRun.last
    expect {
      InboundCsvImportJob.perform_now(batch.id)
    }.to change { deliveries("inbound_schedule.created").count }.by(2)
  end

  # ---- 入庫確定・入庫取消（業務イベント） ----

  it "receiving from the screen fires inbound_schedule.received and not inbound_schedule.updated" do
    create_webhook(%w[inbound_schedule.received inbound_schedule.updated])
    schedule = inbound_schedules(:inb_001)

    expect {
      post inbound_schedule_receiving_path(schedule), params: {
        lines: [
          { id: line_of(schedule, products(:one)).id, shelf_id: shelves(:a001_001).id },
          { id: line_of(schedule, products(:two)).id, shelf_id: shelves(:a002_001).id }
        ]
      }
    }.to change { deliveries("inbound_schedule.received").count }.by(1)
    expect(deliveries("inbound_schedule.updated").count).to eq(0)
    delivery = deliveries("inbound_schedule.received").last
    expect(delivery.payload.dig("data", "status")).to eq("received")
    expect(delivery.payload.dig("data", "lines").first["shelf_code"]).to eq("001")
  end

  it "receiving via the API fires inbound_schedule.received" do
    create_webhook(%w[inbound_schedule.received])

    expect {
      post api_v1_inbound_schedule_receiving_path("INB-2026-001"),
           params: { lines: [
             { product_code: "SKU-001", location_code: "A001", shelf_code: "001" },
             { product_code: "SKU-002", location_code: "A002", shelf_code: "001" }
           ] },
           headers: auth_headers, as: :json
    }.to change { deliveries("inbound_schedule.received").count }.by(1)
    expect(response).to have_http_status(:created)
  end

  it "cancelling a receiving from the screen fires inbound_schedule.receiving_cancelled and not inbound_schedule.updated" do
    create_webhook(%w[inbound_schedule.receiving_cancelled inbound_schedule.updated])
    schedule = inbound_schedules(:inb_001)
    InboundReceiver.new(schedule).receive!(
      line_of(schedule, products(:one)).id => shelves(:a001_001).id,
      line_of(schedule, products(:two)).id => shelves(:a002_001).id
    )

    expect {
      delete inbound_schedule_receiving_path(schedule)
    }.to change { deliveries("inbound_schedule.receiving_cancelled").count }.by(1)
    expect(deliveries("inbound_schedule.updated").count).to eq(0)
    delivery = deliveries("inbound_schedule.receiving_cancelled").last
    expect(delivery.payload.dig("data", "status")).to eq("pending")
  end

  it "cancelling a receiving via the API fires inbound_schedule.receiving_cancelled" do
    create_webhook(%w[inbound_schedule.receiving_cancelled])
    schedule = inbound_schedules(:inb_002)

    expect {
      delete api_v1_inbound_schedule_receiving_path(schedule.schedule_number),
             headers: auth_headers, as: :json
    }.to change { deliveries("inbound_schedule.receiving_cancelled").count }.by(1)
    expect(response).to have_http_status(:success)
    expect(schedule.reload).to be_pending
  end
end
