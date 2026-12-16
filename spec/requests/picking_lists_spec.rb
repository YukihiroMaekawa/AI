# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Picking lists" do
  def packed_order(number: "ORD-PICK-001", quantity: 2)
    order = create_order_with_line(
      order_number: number, product: products(:one), quantity: quantity,
      recipient_name: "ピック太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.reload
  end

  it "show renders the picking list screen with aggregated rows" do
    order = packed_order
    run = order.shipment_boxes.first.packing_run

    get picking_list_path(run)

    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"picking_lists/show"')
    expect(response.body).to include("\"id\":#{run.id}")
    expect(response.body).to include('"total_quantity":2')
    expect(response.body).to include(products(:one).code)
    expect(response.body).to include(order.shipment_boxes.first.slip_number)
  end

  it "show carries the variant label (color and size) per row" do
    variant = create_product(code: "VAR-LBL-PICK", name: "洋服", color: "白", size: "100",
                             volume_rate: 20)
    create_stocked_product(code: variant.sku, quantity: 10,
                           shelf: shelves(:a001_001), product: variant)
    order = create_packed_order(
      order_number: "ORD-PICK-LBL", product: variant, quantity: 2,
      recipient_name: "ピック太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    run = order.shipment_boxes.first.packing_run

    get picking_list_path(run)

    expect(response).to have_http_status(:success)
    expect(response.body).to include('"variant_label":"白 100"')
  end

  it "show is recorded in the audit log as a picking_lists view" do
    run = packed_order.shipment_boxes.first.packing_run

    expect { get picking_list_path(run) }
      .to change { AuditLog.where(feature: "picking_lists", action: "show").count }.by(1)
  end

  it "pdf downloads a picking list PDF for the packing run" do
    run = packed_order.shipment_boxes.first.packing_run

    get picking_list_pdf_path(run)

    expect(response).to have_http_status(:success)
    expect(response.media_type).to eq("application/pdf")
    expect(response.body).to start_with("%PDF")
    expect(response.headers["Content-Disposition"])
      .to include("picking_list_#{run.id}.pdf")
  end

  it "a cancelled packing run cannot be opened" do
    order = packed_order
    run = order.shipment_boxes.first.packing_run
    Shipping::BoxUnpacker.new(order).call

    # 取消で箱が残らなくなった番号は削除されるため、一覧にも出ず開けない
    expect(PackingRun.exists?(run.id)).to be(false)
    get picking_list_path(run.id)
    expect(response).to have_http_status(:not_found)
    get picking_list_pdf_path(run.id)
    expect(response).to have_http_status(:not_found)
  end
end
