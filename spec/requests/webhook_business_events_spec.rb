# frozen_string_literal: true

require "rails_helper"

# 返品・売上計上・ポイント失効の Webhook イベント発火を確認する統合テスト。
# 仕様は docs/specs/warehouse-system/webhooks.md を参照。
RSpec.describe "Webhook business events" do
  # 出荷済みの箱を1つ作る（価格つき商品。売上計上・ポイント付与も起きる）
  def ship_one_box(order_number:, price: 1000, quantity: 2)
    data = create_stocked_product(
      code: "SKU-#{order_number}", quantity: 10, price: price, tax_rate: 10
    )
    order = create_packed_order(
      order_number: order_number, product: data[:product], quantity: quantity,
      warehouse: data[:warehouse], inspect: true
    )
    box = order.shipment_boxes.sole
    Shipping::BoxShipper.new(box).call
    [ order.reload, box.reload ]
  end

  describe "return events" do
    it "return registration fires return.created" do
      webhook = create_webhook(%w[return.created])
      _order, box = ship_one_box(order_number: "WH-RET-001")

      expect {
        ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))
      }.to change { WebhookDelivery.count }.by(1)

      delivery = webhook.webhook_deliveries.sole
      expect(delivery.event).to eq("return.created")
      expect(delivery.subject_label).to eq("返品 #{box.slip_number}")
      expect(delivery.payload.dig("data", "slip_number")).to eq(box.slip_number)
      expect(delivery.payload.dig("data", "order_numbers")).to eq([ "WH-RET-001" ])
      expect(delivery.payload.dig("data", "return_reason_code")).to eq("defective")
      expect(delivery.payload.dig("data", "return_reason_name")).to eq("不良品")
      expect(delivery.payload.dig("data", "restocked")).to eq(false)
    end

    it "return cancellation fires return.cancelled with the pre-delete payload" do
      webhook = create_webhook(%w[return.cancelled])
      _order, box = ship_one_box(order_number: "WH-RET-002")
      record = ShipmentReturn.create!(
        shipment_box: box, return_reason: return_reasons(:customer)
      )

      expect { record.destroy! }.to change { WebhookDelivery.count }.by(1)

      delivery = webhook.webhook_deliveries.sole
      expect(delivery.event).to eq("return.cancelled")
      expect(delivery.payload.dig("data", "slip_number")).to eq(box.slip_number)
      expect(delivery.payload.dig("data", "return_reason_code")).to eq("customer")
    end

    it "restocking a return fires return.restocked" do
      webhook = create_webhook(%w[return.restocked])
      _order, box = ship_one_box(order_number: "WH-RET-003")
      record = ShipmentReturn.create!(
        shipment_box: box, return_reason: return_reasons(:defective)
      )

      expect { Shipping::ReturnRestocker.new(record).call }
        .to change { WebhookDelivery.count }.by(1)

      delivery = webhook.webhook_deliveries.sole
      expect(delivery.event).to eq("return.restocked")
      expect(delivery.payload.dig("data", "restocked")).to eq(true)
      expect(delivery.payload.dig("data", "restocked_at")).to be_present
    end
  end

  describe "sale.recorded" do
    it "fires once with the recorded lines when shipping completes" do
      webhook = create_webhook(%w[sale.recorded])

      ship_one_box(order_number: "WH-SALE-001", price: 1000, quantity: 2)

      delivery = webhook.webhook_deliveries.sole
      expect(delivery.event).to eq("sale.recorded")
      expect(delivery.subject_label).to eq("注文 WH-SALE-001")
      data = delivery.payload["data"]
      expect(data["order_number"]).to eq("WH-SALE-001")
      expect(data["customer_code"]).to eq("CUS-001")
      expect(data["sale_date"]).to eq(Time.zone.today.iso8601)
      expect(data["lines"].size).to eq(1)
      expect(data["lines"].first).to include(
        "product_code" => "SKU-WH-SALE-001", "sales_code" => "SKU-WH-SALE-001",
        "sku" => "SKU-WH-SALE-001", "quantity" => 2,
        "unit_price" => 1000, "tax_rate" => 10,
        "amount_excluding_tax" => 2000, "tax_amount" => 200,
        "amount_including_tax" => 2200
      )
      expect(data["amount_including_tax"]).to eq(2200)
    end

    it "does not fire for an order without prices" do
      create_webhook(%w[sale.recorded])
      data = create_stocked_product(code: "SKU-WH-SALE-002", quantity: 10)
      order = create_packed_order(
        order_number: "WH-SALE-002", product: data[:product], quantity: 1,
        warehouse: data[:warehouse], inspect: true
      )

      expect { Shipping::BoxShipper.new(order.shipment_boxes.sole).call }
        .not_to change { WebhookDelivery.count }
    end

    it "does not fire again when RecordSale is re-run" do
      create_webhook(%w[sale.recorded])
      order, _box = ship_one_box(order_number: "WH-SALE-003")

      expect { Sales::SalesRecorder::RecordSale.call(order) }
        .not_to change { WebhookDelivery.count }
    end
  end

  describe "point.expired" do
    def create_customer_with_overdue_lot(points: 100)
      customer = Customer.create!(
        code: "CUS-WH-EXP", name: "失効テスト顧客", point_balance: points
      )
      customer.point_lots.create!(
        source_kind: "earned", granted_points: points, remaining_points: points,
        expires_on: Date.current - 1
      )
      customer
    end

    it "fires from the expiry batch with expired points and new balance" do
      webhook = create_webhook(%w[point.expired])
      create_customer_with_overdue_lot(points: 100)

      expect { Customers::PointExpirer.call }.to change { WebhookDelivery.count }.by(1)

      delivery = webhook.webhook_deliveries.sole
      expect(delivery.event).to eq("point.expired")
      expect(delivery.subject_label).to eq("顧客 CUS-WH-EXP")
      expect(delivery.payload.dig("data", "customer_code")).to eq("CUS-WH-EXP")
      expect(delivery.payload.dig("data", "expired_points")).to eq(100)
      expect(delivery.payload.dig("data", "point_balance")).to eq(0)
    end

    it "fires from lazy expiry during a manual adjustment" do
      webhook = create_webhook(%w[point.expired])
      customer = create_customer_with_overdue_lot(points: 100)

      expect {
        Customers::CustomerPoints::Adjust.call(customer, direction: "increase", points: 10)
      }.to change { WebhookDelivery.count }.by(1)

      delivery = webhook.webhook_deliveries.sole
      expect(delivery.payload.dig("data", "expired_points")).to eq(100)
      # 失効後の残高0に手動追加10が乗る前の値（失効時点の残高）
      expect(delivery.payload.dig("data", "point_balance")).to eq(0)
    end

    it "does not fire when nothing is overdue" do
      create_webhook(%w[point.expired])
      customer = Customer.create!(
        code: "CUS-WH-OK", name: "期限内顧客", point_balance: 50
      )
      customer.point_lots.create!(
        source_kind: "earned", granted_points: 50, remaining_points: 50,
        expires_on: Date.current + 30
      )

      expect { Customers::PointExpirer.call }.not_to change { WebhookDelivery.count }
    end
  end
end
