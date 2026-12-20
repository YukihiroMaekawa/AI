# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Orders CRUD" do
  def valid_params
    { order: {
      order_number: "ORD-2026-100", customer_id: customers(:cus_one).id, used_points: 0,
      lines: [ { product_variant_id: product_variants(:one).id, quantity: 2 } ],
      recipient_name: "新規太郎", recipient_address: "東京都新宿区1-1",
      recipient_phone: "", delivery_date: "2026-12-20", status: "pending",
      payment_method: "credit_card"
    } }
  end

  it "create order with valid params" do
    expect {
      expect {
        post orders_path, params: valid_params
      }.to change { OrderLine.count }.by(1)
    }.to change { Order.count }.by(1)
    expect(response).to redirect_to(orders_path)
  end

  it "create order from flat JSON body like the Inertia form sends" do
    # Inertia の useForm は order ルートなしのフラットな JSON を送る。
    # wrap_parameters が lines を params[:order] から落とさないことの回帰テスト
    expect {
      expect {
        post orders_path, params: {
          order_number: "ORD-2026-101", customer_id: customers(:cus_one).id, used_points: 0,
          lines: [ { product_variant_id: product_variants(:one).id, quantity: 2 } ],
          recipient_name: "JSON太郎", recipient_address: "東京都新宿区1-1",
          recipient_phone: "", delivery_date: "2026-12-20", status: "pending", carrier: "yamato",
          payment_method: "credit_card"
        }, as: :json
      }.to change { OrderLine.count }.by(1)
    }.to change { Order.count }.by(1)
    expect(response).to redirect_to(orders_path)
  end

  it "create order with a payment method and show it in the list props" do
    params = valid_params
    params[:order][:payment_method] = "bank_transfer"
    post orders_path, params: params
    order = Order.find_by!(order_number: "ORD-2026-100")
    expect(order.payment_method).to eq("bank_transfer")
    expect(order.payment_method_label).to eq("銀行振込")

    get orders_path
    expect(response.body).to include("銀行振込")
  end

  it "saves and labels a delivery time preference" do
    params = valid_params
    params[:order][:delivery_time_slot] = "14_16"
    params[:order][:recipient_latitude] = "35.681236"
    params[:order][:recipient_longitude] = "139.767125"

    post orders_path, params: params

    order = Order.find_by!(order_number: "ORD-2026-100")
    expect(order.delivery_time_slot).to eq("14_16")
    expect(order.delivery_time_slot_label).to eq("14時〜16時")
    expect(order.recipient_latitude).to eq(BigDecimal("35.681236"))
    expect(order.recipient_longitude).to eq(BigDecimal("139.767125"))
  end

  it "rejects an unsupported delivery time preference" do
    params = valid_params
    params[:order][:delivery_time_slot] = "overnight"

    expect { post orders_path, params: params }.not_to change(Order, :count)
    expect(response).to redirect_to(new_order_path)
  end

  it "create order without a payment method is rejected" do
    params = valid_params
    params[:order].delete(:payment_method)
    expect {
      post orders_path, params: params
    }.not_to change { Order.count }
    expect(response).to redirect_to(new_order_path)
  end

  it "create order with multiple lines" do
    params = valid_params
    params[:order][:lines] = [
      { product_variant_id: product_variants(:one).id, quantity: 2 },
      { product_variant_id: product_variants(:two).id, quantity: 3 }
    ]
    expect {
      post orders_path, params: params
    }.to change { OrderLine.count }.by(2)
    order = Order.find_by!(order_number: "ORD-2026-100")
    expect(order.total_quantity).to eq(5)
  end

  it "create with duplicate order number is rejected" do
    expect {
      post orders_path, params: valid_params.merge(order: valid_params[:order].merge(order_number: "ORD-2026-001"))
    }.not_to change { Order.count }
  end

  it "create with blank recipient and delivery date is rejected" do
    params = valid_params
    params[:order].merge!(recipient_name: "", recipient_address: "", delivery_date: "")
    expect {
      post orders_path, params: params
    }.not_to change { Order.count }
    expect(response).to redirect_to(new_order_path)
    follow_redirect!
    expect(response.body).to include("Recipient name can't be blank")
    expect(response.body).to include("Recipient address can't be blank")
    expect(response.body).to include("Delivery date can't be blank")
  end

  it "create with unknown product is rejected" do
    params = valid_params
    params[:order][:lines] = [ { product_variant_id: 999_999, quantity: 1 } ]
    expect {
      post orders_path, params: params
    }.not_to change { Order.count }
  end

  it "update changes fields and lines but not order number, and product with orders cannot be destroyed" do
    # ord_001 は使用ポイント10ptのため、差し替え先も金額確定商品にする
    product_variants(:two).update!(price: 1000, tax_rate: 10)
    order = orders(:ord_001)
    patch order_path(order), params: { order: {
      order_number: "CHANGED",
      lines: [ { product_variant_id: product_variants(:two).id, quantity: 9 } ],
      recipient_name: "変更名", recipient_address: "変更住所", recipient_phone: "03-0000",
      delivery_date: "2026-12-25", status: "shipped"
    } }
    expect(response).to redirect_to(orders_path)
    order.reload
    expect(order.order_number).to eq("ORD-2026-001")
    expect(order.total_quantity).to eq(9)
    expect(order.order_lines.first.product_variant).to eq(product_variants(:two))
    expect(order.status).to eq("pending") # status は編集画面から変更できない

    expect {
      delete product_path(products(:one))
    }.not_to change { Product.count }
  end

  it "create with used points redeems from the customer balance" do
    # ポイント利用は金額確定注文のみ（税抜1,000円×2個・税込2,200円）
    product_variants(:one).update!(price: 1000, tax_rate: 10)
    params = valid_params
    params[:order][:used_points] = 21
    post orders_path, params: params
    expect(response).to redirect_to(orders_path)
    expect(customers(:cus_one).reload.point_balance).to eq(70)
    order = Order.find_by!(order_number: "ORD-2026-100")
    expect(order.customer).to eq(customers(:cus_one))
    expect(order.used_points).to eq(21)
    # 1pt = 1円の割引として合計から引く
    expect(order.point_discount_amount).to eq(21)
    expect(order.total_amount).to eq(2179)
  end

  it "create without a customer is rejected" do
    params = valid_params
    params[:order].delete(:customer_id)
    expect {
      post orders_path, params: params
    }.not_to change { Order.count }
    expect(response).to redirect_to(new_order_path)
  end

  it "create with used points over the balance is rejected" do
    params = valid_params
    params[:order][:used_points] = 92
    expect {
      post orders_path, params: params
    }.not_to change { Order.count }
    expect(customers(:cus_one).reload.point_balance).to eq(91)
  end

  it "destroy removes the order" do
    order = orders(:ord_003)
    expect {
      delete order_path(order)
    }.to change { Order.count }.by(-1)
    expect(response).to redirect_to(orders_path)
  end

  it "completes a ticket-only order through the issuance action" do
    ticket = create_ticket_product(code: "ORD-TICKET-ISSUE")
    order = create_order_with_line(order_number: "ORD-TICKET-ISSUE", product: ticket, quantity: 1)

    post issue_tickets_order_path(order)

    expect(response).to redirect_to(orders_path)
    expect(order.reload).to be_ticket_issued
    expect(order).to be_tickets_issued
    expect(order).not_to be_ticket_issuable
    expect(SalesRecord.where(order: order, kind: "sale").count).to eq(1)
    issuance = order.ticket_issuances.first
    expect(issuance.issuance_method).to eq("qr")

    get orders_path
    listed_order = inertia_props.fetch("orders").find { |item| item["id"] == order.id }
    expect(listed_order).to include(
      "ticket_issuances_count" => 1,
      "ticket_issuance_status_label" => "発券済"
    )
    expect(response.body).not_to include(issuance.ticket_code)

    get ticket_issuances_order_path(order)
    expect(response).to have_http_status(:success)
    expect(response.body).to include(issuance.ticket_code)
    expect(AuditLog.where(subject_type: "TicketIssuance", subject_id: issuance.id)
                   .pluck(:field_changes).to_s).not_to include(issuance.ticket_code)

    sign_in_as(create_user_with_screens(%w[orders], operations: %w[read]))
    get ticket_issuances_order_path(order)
    expect(response).to have_http_status(:forbidden)
    expect(response.body).not_to include(issuance.ticket_code)
  end

  it "update of an allocated order is rejected even with a status change" do
    order = create_allocated_order(order_number: "ORD-2026-110", product: products(:one), quantity: 2)
    stock = order.allocations.first.stock
    allocated_before = stock.allocated_quantity

    patch order_path(order), params: { order: {
      lines: [ { product_variant_id: product_variants(:one).id, quantity: 2 } ],
      recipient_name: "変更名", recipient_address: "変更住所",
      delivery_date: "2026-12-25", status: "pending"
    } }

    expect(response).to redirect_to(edit_order_path(order))
    order.reload
    expect(order.status).to eq("allocated")
    expect(order.recipient_name).to eq("テスト太郎")
    expect(order.allocations.count).to eq(1)
    expect(stock.reload.allocated_quantity).to eq(allocated_before)
  end

  it "destroy of an allocated order is rejected" do
    order = create_allocated_order(order_number: "ORD-2026-111", product: products(:one), quantity: 2)

    expect {
      delete order_path(order)
    }.not_to change { Order.count }
    expect(response).to redirect_to(orders_path)
  end
end
