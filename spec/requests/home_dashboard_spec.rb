# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Home dashboard" do
  context "the dashboard page" do
    before { get root_path }

    it "renders the home component" do
      expect(response).to have_http_status(:success)
      expect(response.body).to include('"component":"home/index"')
    end

    it "includes chart data and recent orders" do
      expect(response.body).to include('"daily_orders"')
      expect(response.body).to include('"status_breakdown"')
      expect(response.body).to include('"monthly_orders"')
      expect(response.body).to include('"recent_orders"')
    end

    it "includes the monthly order summary" do
      expect(response.body).to include('"orders_this_month"')
      expect(response.body).to include('"orders_delta_percent"')
      expect(response.body).to include('"total_orders"')
    end
  end

  it "status breakdown counts match fixtures" do
    get root_path
    body = response.body
    # fixtures: pending 1 (ord_001), shipped 1 (ord_002), cancelled 1 (ord_003), allocated 0
    expect(body).to include('"name":"未出荷","value":1')
    expect(body).to include('"name":"出荷済","value":1')
    expect(body).to include('"name":"キャンセル","value":1')
  end

  it "daily orders covers 14 days" do
    get root_path
    dates = response.body.scan(/"date":"\d{2}\/\d{2}","orders":\d+/)
    expect(dates.size).to eq(14)
  end

  it "low_stock_alerts prop is empty when nothing alerts" do
    get root_path
    expect(inertia_props.fetch("low_stock_alerts")).to eq([])
  end

  it "low_stock_alerts prop lists products below their threshold" do
    product = create_stocked_product(code: "HD-LOW", quantity: 2, low_stock_threshold: 5)[:product]
    get root_path
    expect(inertia_props.fetch("low_stock_alerts")).to eq([ {
      "product_variant_id" => product.id,
      "product_label" => "HD-LOW 商品HD-LOW",
      "unallocated_quantity" => 2,
      "low_stock_threshold" => 5
    } ])
    expect(inertia_props.fetch("low_stock_alerts_total")).to eq(1)
    expect(inertia_props.fetch("low_stock_alerts_hidden_count")).to eq(0)
  end

  it "overdue props are empty when nothing is overdue" do
    travel_to Time.zone.local(2026, 11, 30, 12, 0, 0) do
      get root_path
      expect(inertia_props.fetch("overdue_orders")).to eq([])
      expect(inertia_props.fetch("overdue_inbound_schedules")).to eq([])
    end
  end

  it "overdue_orders prop lists unshipped orders past delivery date with days overdue" do
    travel_to Time.zone.local(2026, 12, 5, 12, 0, 0) do
      create_order_with_line(order_number: "ORD-HD-TODAY", product: products(:one),
                             quantity: 1, delivery_date: Date.new(2026, 12, 5))
      get root_path
      # フィクスチャの ORD-2026-001（2026-12-01・未出荷）が4日遅延で載る。
      # 当日期限の注文は遅延に含めない
      overdue = inertia_props.fetch("overdue_orders")
      expect(overdue.map { |o| o["order_number"] }).to eq(%w[ORD-2026-001])
      expect(overdue.first["delivery_date"]).to eq("2026-12-01")
      expect(overdue.first["days_overdue"]).to eq(4)
      expect(inertia_props.fetch("overdue_orders_total")).to eq(1)
      expect(inertia_props.fetch("overdue_orders_hidden_count")).to eq(0)
    end
  end

  it "overdue_inbound_schedules prop lists pending schedules past scheduled date" do
    travel_to Time.zone.local(2026, 12, 5, 12, 0, 0) do
      schedule = InboundSchedule.new(
        schedule_number: "INB-HD-LATE", supplier: suppliers(:sup_one),
        warehouse: warehouses(:main), scheduled_date: Date.new(2026, 12, 3), status: "pending"
      )
      schedule.inbound_schedule_lines.build(product_variant: product_variants(:one), quantity: 1)
      schedule.save!

      get root_path
      overdue = inertia_props.fetch("overdue_inbound_schedules")
      expect(overdue.map { |s| s["schedule_number"] }).to eq(%w[INB-HD-LATE])
      expect(overdue.first["scheduled_date"]).to eq("2026-12-03")
      expect(overdue.first["days_overdue"]).to eq(2)
      expect(inertia_props.fetch("overdue_inbound_schedules_total")).to eq(1)
      expect(inertia_props.fetch("overdue_inbound_schedules_hidden_count")).to eq(0)
    end
  end
end
