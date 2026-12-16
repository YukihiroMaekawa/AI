# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Inbound receivings" do
  describe "GET receiving page" do
    it "shows shelf options limited to the schedule's warehouse for a pending schedule" do
      get inbound_schedule_receiving_path(inbound_schedules(:inb_001))

      expect(response).to have_http_status(:success)
      expect(response.body).to include("INB-2026-001")
      expect(response.body).to include("A001 第1倉庫 / 棚001")
      expect(response.body).to include("A002 第2倉庫 / 棚001")
    end

    it "shows the received shelves and timestamps for a received schedule" do
      get inbound_schedule_receiving_path(inbound_schedules(:inb_002))

      expect(response).to have_http_status(:success)
      expect(response.body).to include("INB-2026-002")
      expect(response.body).to include("A001 第1倉庫 / 棚001")
      # フィクスチャの received_at（2026-12-18 10:00:00）は UTC 保存値で、
      # 表示は日本時間（+9時間）の 19:00 になる
      expect(response.body).to include("2026-12-18 19:00")
    end
  end

  describe "POST receive" do
    it "adds the quantities to the chosen shelves and marks the schedule received" do
      schedule = inbound_schedules(:inb_001)
      stock_one = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))
      stock_two = Stock.find_by!(product_variant: product_variants(:two), shelf: shelves(:a002_001))

      post inbound_schedule_receiving_path(schedule), params: {
        lines: [
          { id: line_of(schedule, products(:one)).id, shelf_id: shelves(:a001_001).id },
          { id: line_of(schedule, products(:two)).id, shelf_id: shelves(:a002_001).id }
        ]
      }

      expect(response).to redirect_to(inbound_schedules_path)
      expect(stock_one.reload.quantity).to eq(20)
      expect(stock_two.reload.quantity).to eq(10)
      expect(schedule.reload).to be_received
    end

    it "receives into lots split by the expiry date given per line" do
      schedule = inbound_schedules(:inb_001)

      post inbound_schedule_receiving_path(schedule), params: {
        lines: [
          { id: line_of(schedule, products(:one)).id, shelf_id: shelves(:a001_001).id,
            expiry_date: "2027-03-31" },
          { id: line_of(schedule, products(:two)).id, shelf_id: shelves(:a002_001).id }
        ]
      }

      expect(response).to redirect_to(inbound_schedules_path)
      lot = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001),
                           expiry_date: Date.new(2027, 3, 31))
      expect(lot.quantity).to eq(10)
      expect(lot.lot_number).to be_present
      # 期限を付けた分は期限なしロットへ合算されない
      no_expiry = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001), expiry_date: nil)
      expect(no_expiry.quantity).to eq(10)
      expect(line_of(schedule.reload, products(:one)).expiry_date).to eq(Date.new(2027, 3, 31))
    end

    it "accepts a flat JSON body like the Inertia form sends" do
      schedule = inbound_schedules(:inb_001)
      stock_one = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))

      post inbound_schedule_receiving_path(schedule), params: {
        lines: [
          { id: line_of(schedule, products(:one)).id, shelf_id: shelves(:a001_001).id },
          { id: line_of(schedule, products(:two)).id, shelf_id: shelves(:a001_002).id }
        ]
      }, as: :json

      expect(response).to redirect_to(inbound_schedules_path)
      expect(stock_one.reload.quantity).to eq(20)
      expect(schedule.reload).to be_received
    end

    it "rejects a shelf from another warehouse and changes nothing" do
      sub_location = Location.create!(warehouse: warehouses(:sub), code: "B001", name: "サブロケ")
      sub_shelf = Shelf.create!(location: sub_location, code: "001", name: "サブ棚")
      schedule = inbound_schedules(:inb_001)
      stock_one = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))

      post inbound_schedule_receiving_path(schedule), params: {
        lines: [
          { id: line_of(schedule, products(:one)).id, shelf_id: sub_shelf.id },
          { id: line_of(schedule, products(:two)).id, shelf_id: shelves(:a002_001).id }
        ]
      }

      expect(response).to redirect_to(inbound_schedule_receiving_path(schedule))
      expect(stock_one.reload.quantity).to eq(10)
      expect(schedule.reload).to be_pending
    end
  end

  describe "DELETE cancel" do
    it "subtracts the received quantities and returns the schedule to pending" do
      schedule = inbound_schedules(:inb_002)
      stock = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))

      delete inbound_schedule_receiving_path(schedule)

      expect(response).to redirect_to(inbound_schedules_path)
      expect(stock.reload.quantity).to eq(3)
      expect(schedule.reload).to be_pending
      line = line_of(schedule, products(:one))
      expect(line.shelf_id).to be_nil
      expect(line.received_at).to be_nil
    end

    it "is blocked with a reason when the received quantity is already allocated" do
      schedule = inbound_schedules(:inb_002)
      stock = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))
      # 在庫10個のうち8個が引当済み → 差し引けるのは2個で入庫分7個に足りない
      stock.update!(allocated_quantity: 8)

      delete inbound_schedule_receiving_path(schedule)

      expect(response).to redirect_to(inbound_schedule_receiving_path(schedule))
      expect(stock.reload.quantity).to eq(10)
      expect(schedule.reload).to be_received
    end
  end
end
