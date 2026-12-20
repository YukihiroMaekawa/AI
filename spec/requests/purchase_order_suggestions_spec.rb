# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Purchase order suggestions" do
  def create_sales_record(variant:, quantity:)
    SalesRecord.create!(
      sale_date: Date.current, kind: "sale", customer: customers(:cus_one),
      order_number: "ORD-PO-SUG-REQ-#{SecureRandom.hex(3)}",
      product_code: variant.product.code, product_name: variant.product.name,
      sales_code: variant.sales_code, sku: variant.sku, product_variant: variant,
      quantity: quantity, unit_price: 100, tax_rate: 10,
      amount_excluding_tax: quantity * 100, tax_amount: quantity * 10,
      amount_including_tax: quantity * 110
    )
  end

  it "displays supplier groups and explicitly identifies products without sales history" do
    stocked = create_stocked_product(code: "PO-SUG-INDEX", quantity: 0,
                                     default_supplier: suppliers(:sup_one))
    no_history = create_stocked_product(code: "PO-SUG-INDEX-NONE", quantity: 0)
    create_sales_record(variant: stocked[:product_variant], quantity: 28)

    get purchase_order_suggestions_path, params: { period_days: 14 }

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("purchase_order_suggestions/index")
    expect(inertia_props.fetch("period_days")).to eq(14)
    expect(inertia_props.dig("groups", 0, "supplier_label")).to eq(suppliers(:sup_one).label)
    expect(inertia_props.dig("groups", 0, "rows").map { |row| row.fetch("sku") })
      .to include("PO-SUG-INDEX")
    expect(inertia_prop_values("no_history_rows", "sku")).to include(no_history[:product_variant].sku)
    expect(AuditLog.where(feature: "purchase_orders", action: "index")).to exist
  end

  it "registers a confirmed draft with server-calculated quantity and records the change" do
    stocked = create_stocked_product(code: "PO-SUG-CREATE", quantity: 2,
                                     default_supplier: suppliers(:sup_one))
    create_sales_record(variant: stocked[:product_variant], quantity: 28)

    expect {
      post purchase_order_suggestions_path, params: {
        supplier_id: suppliers(:sup_one).id,
        warehouse_id: warehouses(:main).id,
        period_days: 14,
        quantity: 999
      }
    }.to change(PurchaseOrder, :count).by(1)

    purchase_order = PurchaseOrder.order(:id).last
    expect(response).to redirect_to(purchase_order_path(purchase_order))
    expect(purchase_order).to be_draft
    expect(purchase_order.purchase_order_lines.sole.quantity).to eq(12)
    expect(AuditLog.where(feature: "purchase_orders", action: "created")).to exist
  end

  it "requires the suggestion screen create permission" do
    user = create_user_with_screens(
      %w[purchase_order_suggestions],
      email: "purchase-order-suggestions-reader@example.com",
      role_name: "発注提案閲覧担当",
      operations: %w[read]
    )
    sign_in_as(user)

    expect {
      post purchase_order_suggestions_path, params: {
        supplier_id: suppliers(:sup_one).id,
        warehouse_id: warehouses(:main).id
      }
    }.not_to change(PurchaseOrder, :count)
    expect(response).to have_http_status(:forbidden)
  end
end
