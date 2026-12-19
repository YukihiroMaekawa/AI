# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Supplier payment notices" do
  def create_completed_purchase_order(supplier:, order_date:)
    variant = create_product(code: "PAY-REQ-#{SecureRandom.hex(3).upcase}")
    order = PurchaseOrder.new(supplier: supplier, warehouse: warehouses(:main),
                              order_date: order_date,
                              desired_delivery_date: order_date + 7,
                              status: "completed")
    order.purchase_order_lines.build(product_variant: variant, quantity: 2,
                                     unit_price: 1000, tax_rate: 10)
    order.save!
    order
  end

  it "issues, lists, shows and cancels a payment notice" do
    supplier = Supplier.create!(code: "PAY-REQ", name: "請求リクエスト仕入先",
                                closing_day: 20)
    create_completed_purchase_order(supplier: supplier,
                                    order_date: Date.current.prev_month.beginning_of_month + 10)

    post supplier_payment_notices_path,
         params: { target_month: Date.current.prev_month.strftime("%Y-%m"),
                   supplier_id: supplier.id }
    expect(response).to redirect_to(supplier_payment_notices_path)
    notice = SupplierPaymentNotice.last
    expect(notice).to be_present
    expect(notice.amount_including_tax).to eq(2200)
    expect(flash[:notice]).to include("1件発行")

    get supplier_payment_notices_path,
        params: { supplier_id: supplier.id, status: "issued" }
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"supplier_payment_notices/index"')
    expect(inertia_props.fetch("notices").map { |row| row["id"] }).to eq([ notice.id ])
    expect(inertia_props.fetch("statuses").map { |option| option["value"] })
      .to eq(SupplierPaymentNotice::STATUSES.keys)

    get supplier_payment_notice_path(notice)
    expect(response).to have_http_status(:success)
    props = inertia_props.fetch("notice")
    expect(props).to include("status_label" => "発行済み", "cancellable" => true,
                             "amount_including_tax" => 2200)
    expect(props.fetch("lines").size).to eq(1)
    expect(props.fetch("tax_breakdown")).to eq(
      [ { "tax_rate" => 10, "taxable_amount" => 2000, "tax_amount" => 200 } ]
    )

    post cancel_supplier_payment_notice_path(notice)
    expect(response).to redirect_to(supplier_payment_notice_path(notice))
    expect(notice.reload).to be_cancelled

    post cancel_supplier_payment_notice_path(notice)
    expect(response).to redirect_to(supplier_payment_notice_path(notice))
    expect(notice.reload).to be_cancelled
  end

  it "shows an error when there is nothing to issue" do
    supplier = Supplier.create!(code: "PAY-REQ2", name: "仕入れなし仕入先",
                                closing_day: 31)

    post supplier_payment_notices_path,
         params: { target_month: Date.current.prev_month.strftime("%Y-%m"),
                   supplier_id: supplier.id }

    expect(response).to redirect_to(supplier_payment_notices_path)
    expect(SupplierPaymentNotice.count).to eq(0)
  end

  it "shows an error for an unknown supplier" do
    post supplier_payment_notices_path,
         params: { target_month: Date.current.strftime("%Y-%m"), supplier_id: 999_999 }

    expect(response).to redirect_to(supplier_payment_notices_path)
    expect(SupplierPaymentNotice.count).to eq(0)
  end
end
