# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Purchase orders" do
  def valid_params
    { purchase_order: {
      supplier_id: suppliers(:sup_one).id,
      warehouse_id: warehouses(:main).id,
      order_date: "2026-12-11",
      desired_delivery_date: "2026-12-18",
      lines: [
        { product_variant_id: product_variants(:one).id, quantity: 2, unit_price: 1000, tax_rate: 10 },
        { product_variant_id: product_variants(:two).id, quantity: 1, unit_price: 500, tax_rate: 8 }
      ]
    } }
  end

  def create_purchase_order!
    post purchase_orders_path, params: valid_params
    PurchaseOrder.order(:id).last
  end

  it "create purchase order with auto number and server-computed amounts" do
    expect {
      expect {
        post purchase_orders_path, params: valid_params
      }.to change { PurchaseOrderLine.count }.by(2)
    }.to change { PurchaseOrder.count }.by(1)

    purchase_order = PurchaseOrder.order(:id).last
    expect(response).to redirect_to(purchase_order_path(purchase_order))
    expect(purchase_order.order_number).to match(/\APO-20261211-\d{6}\z/)
    expect(purchase_order).to be_draft
    # 税抜小計 2500、税額 200（10%）+ 40（8%）= 240、合計 2740
    expect(purchase_order.subtotal).to eq(2500)
    expect(purchase_order.tax_total).to eq(240)
    expect(purchase_order.total_amount).to eq(2740)
  end

  it "create purchase order from flat JSON body like the Inertia form sends" do
    expect {
      post purchase_orders_path, params: valid_params[:purchase_order], as: :json
    }.to change { PurchaseOrder.count }.by(1)
    expect(response).to redirect_to(purchase_order_path(PurchaseOrder.order(:id).last))
  end

  it "index lists purchase orders with status label and total amount" do
    purchase_order = create_purchase_order!
    get purchase_orders_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include(purchase_order.order_number)
    expect(response.body).to include("仕入先A")
    expect(response.body).to include("下書き")
    expect(response.body).to include('"total_amount":2740')
  end

  it "index filters by supplier and status" do
    purchase_order = create_purchase_order!

    get purchase_orders_path, params: { supplier_id: suppliers(:sup_two).id }
    expect(inertia_prop_values("purchase_orders", "order_number")).to eq([])

    get purchase_orders_path, params: { status: "ordered" }
    expect(inertia_prop_values("purchase_orders", "order_number")).to eq([])

    get purchase_orders_path, params: { status: "draft" }
    expect(inertia_prop_values("purchase_orders", "order_number")).to eq([ purchase_order.order_number ])
  end

  it "show displays lines, tax breakdown and operation flags" do
    purchase_order = create_purchase_order!
    get purchase_order_path(purchase_order)
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"tax_breakdown"')
    expect(response.body).to include('"tax_rate":10,"taxable_amount":2000,"tax_amount":200')
    expect(response.body).to include('"tax_rate":8,"taxable_amount":500,"tax_amount":40')
    expect(response.body).to include('"placeable":true')
    expect(response.body).to include('"completable":false')
  end

  it "new form props include products with default supplier for autofill" do
    product_registries(:one).update!(default_supplier: suppliers(:sup_two))

    get new_purchase_order_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include(%("default_supplier_id":#{suppliers(:sup_two).id}))
    expect(response.body).to include('"tax_rates"')
  end

  it "update replaces lines while draft, and is rejected after ordering" do
    purchase_order = create_purchase_order!

    patch purchase_order_path(purchase_order), params: { purchase_order: {
      supplier_id: suppliers(:sup_one).id, warehouse_id: warehouses(:main).id,
      order_date: "2026-12-11", desired_delivery_date: "2026-12-20",
      lines: [ { product_variant_id: product_variants(:one).id, quantity: 1, unit_price: 100, tax_rate: 10 } ]
    } }
    expect(response).to redirect_to(purchase_order_path(purchase_order))
    expect(purchase_order.reload.total_amount).to eq(110)

    purchase_order.place_order!
    patch purchase_order_path(purchase_order), params: { purchase_order: {
      supplier_id: suppliers(:sup_one).id, warehouse_id: warehouses(:main).id,
      order_date: "2026-12-11", desired_delivery_date: "2026-12-20",
      lines: [ { product_variant_id: product_variants(:one).id, quantity: 9, unit_price: 100, tax_rate: 10 } ]
    } }
    expect(response).to redirect_to(edit_purchase_order_path(purchase_order))
    expect(purchase_order.reload.total_quantity).to eq(1)
  end

  it "edit screen is not opened for non-draft purchase orders" do
    purchase_order = create_purchase_order!
    purchase_order.place_order!

    get edit_purchase_order_path(purchase_order)
    expect(response).to redirect_to(purchase_order_path(purchase_order))
  end

  it "transitions draft -> ordered -> completed via member actions" do
    purchase_order = create_purchase_order!

    post place_order_purchase_order_path(purchase_order)
    expect(response).to redirect_to(purchase_order_path(purchase_order))
    expect(purchase_order.reload).to be_ordered

    post complete_purchase_order_path(purchase_order)
    expect(purchase_order.reload).to be_completed

    # 完了後はキャンセルできない
    post cancel_purchase_order_path(purchase_order)
    expect(purchase_order.reload).to be_completed
  end

  it "cancel is allowed from draft and ordered" do
    draft = create_purchase_order!
    post cancel_purchase_order_path(draft)
    expect(draft.reload).to be_cancelled

    ordered = create_purchase_order!
    ordered.place_order!
    post cancel_purchase_order_path(ordered)
    expect(ordered.reload).to be_cancelled
  end

  it "destroy is allowed only while draft" do
    purchase_order = create_purchase_order!
    expect {
      delete purchase_order_path(purchase_order)
    }.to change { PurchaseOrder.count }.by(-1)
    expect(response).to redirect_to(purchase_orders_path)

    ordered = create_purchase_order!
    ordered.place_order!
    expect {
      delete purchase_order_path(ordered)
    }.not_to change { PurchaseOrder.count }
  end

  it "pdf downloads the purchase order sheet" do
    purchase_order = create_purchase_order!
    get pdf_purchase_order_path(purchase_order)

    expect(response).to have_http_status(:success)
    expect(response.media_type).to eq("application/pdf")
    expect(response.headers["Content-Disposition"])
      .to include("purchase_order_#{purchase_order.order_number}.pdf")
    expect(response.body).to start_with("%PDF")
  end

  it "records audit logs under the purchase_orders feature" do
    purchase_order = create_purchase_order!
    post place_order_purchase_order_path(purchase_order)

    logs = AuditLog.where(feature: "purchase_orders")
    expect(logs).to be_present
    expect(logs.map(&:action)).to include("created", "place_order")
  end

  it "registry default supplier can be saved from the product form" do
    variant = product_variants(:one)
    patch product_path(products(:one)), params: { product: {
      name: products(:one).name,
      product_variants_attributes: [ {
        id: variant.id, sales_code: variant.sales_code, sku: variant.sku,
        product_registry_attributes: {
          id: variant.product_registry.id, category: variant.product_registry.category,
          weight_grams: variant.product_registry.weight_grams,
          packing_type: variant.product_registry.packing_type,
          default_supplier_id: suppliers(:sup_two).id
        }
      } ]
    } }
    expect(response).to redirect_to(products_path)
    expect(variant.reload.product_registry.default_supplier).to eq(suppliers(:sup_two))

    get products_path
    expect(response.body).to include("SUP-002 仕入先B")
  end
end
