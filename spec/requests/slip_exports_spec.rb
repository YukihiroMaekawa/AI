# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Slip exports" do
  def packed_run(number: "ORD-SE-001")
    order = create_order_with_line(
      order_number: number, product: products(:one), quantity: 2,
      recipient_name: "伝票太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.reload.shipment_boxes.first.packing_run
  end

  it "index lists packing runs with box counts and export status" do
    run = packed_run

    get slip_exports_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"slip_exports/index"')
    expect(response.body).to include("\"id\":#{run.id}")
    expect(response.body).to include('"boxes_count":1')
    expect(response.body).to include('"exported":false')
    expect(response.body).to include('"exportable":true')
  end

  it "index paginates packing runs" do
    get slip_exports_path
    before = response.body[/"total_count":(\d+)/, 1].to_i

    # ページネーションの検証に箱の中身は不要なため、注文登録→引当→箱割りの
    # フルフローではなく PackingRun を直接作る（21件分の処理時間を避ける）
    21.times { PackingRun.create! }

    get slip_exports_path
    expect(response.body[/"total_count":(\d+)/, 1].to_i).to eq(before + 21)
    expect(response.body.scan(/"boxes_count":/).size).to eq(20)

    get slip_exports_path, params: { page: 2 }
    expect(response).to have_http_status(:success)
    expect(response.body.scan(/"boxes_count":/).size).to eq(before + 1)
  end

  it "index shows exported_at for exported runs" do
    run = packed_run(number: "ORD-SE-201")
    run.update!(exported_at: Time.current)

    get slip_exports_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"exported":true')
    expect(response.body).to match(/"exported_at":"\d{4}-\d{2}-\d{2}T/)
  end

  it "bulk export with no unexported runs does not start a batch" do
    exported = packed_run(number: "ORD-SE-202")
    exported.update!(exported_at: Time.current)

    expect {
      post bulk_export_slip_exports_path, params: { packing_run_ids: [ exported.id ] }
    }.not_to change { BatchRun.count }
    expect(response).to redirect_to(slip_exports_path)
    follow_redirect!
    expect(response.body).to include("出力対象が選択されていません")
  end

  it "individual export starts a slip_export batch and redirects to it" do
    run = packed_run

    expect {
      post export_slip_export_path(run)
    }.to change { BatchRun.where(kind: "slip_export").count }.by(1)
    batch = BatchRun.where(kind: "slip_export").last
    expect(response).to redirect_to(batch_run_path(batch))
    expect(batch.input["packing_run_ids"]).to eq([ run.id ])
    expect(batch.total_count).to be_nil
  end

  it "exporting an already exported run does not start a batch" do
    run = packed_run
    run.update!(exported_at: Time.current)

    expect {
      post export_slip_export_path(run)
    }.not_to change { BatchRun.count }
    expect(response).to redirect_to(slip_exports_path)
  end

  it "bulk export starts one batch for the selected unexported runs only" do
    run_a = packed_run(number: "ORD-SE-101")
    run_b = packed_run(number: "ORD-SE-102")
    exported = packed_run(number: "ORD-SE-103")
    exported.update!(exported_at: Time.current)

    expect {
      post bulk_export_slip_exports_path, params: { packing_run_ids: [ run_a.id, run_b.id, exported.id ] }
    }.to change { BatchRun.where(kind: "slip_export").count }.by(1)
    batch = BatchRun.where(kind: "slip_export").last
    expect(response).to redirect_to(batch_run_path(batch))
    expect(batch.input["packing_run_ids"]).to eq([ run_a.id, run_b.id ])
    expect(batch.total_count).to be_nil
  end
end
