# frozen_string_literal: true

require "rails_helper"

# 期限切れ数の即時同期とロット加算の複合条件（C2相当）:
# 賞味期限（過去・当日・未来・なし）× 変更経路（作成・数量変更・期限変更・
# 引当済み数のみの変更・明示指定）で、期限切れ数が定義
# （期限切れロットは残数全量、そうでなければ0）に即時追随することを固定する。
# 入庫・移動・返品戻し・在庫登録は Stock.add_to_lot! を共有するため、
# その合算・新規作成・検証もここで固定する。
RSpec.describe "Stock expired quantity sync" do
  # 2026-12-10 を「今日」として、期限の境界を固定する
  around do |example|
    travel_to(Date.new(2026, 12, 10)) { example.run }
  end

  def create_lot(code:, quantity:, expiry_date: nil, expired_quantity: nil, allocated_quantity: 0)
    data = create_stocked_product(code: code, quantity: 0, allocated_quantity: 0)
    attrs = { product_variant: data[:product], shelf: shelves(:a001_001), quantity: quantity,
              expiry_date: expiry_date, allocated_quantity: allocated_quantity }
    attrs[:expired_quantity] = expired_quantity unless expired_quantity.nil?
    stock = Stock.new(attrs)
    # 廃棄後など在庫数が引当済み数を下回った状態の再現用
    stock.allow_quantity_below_allocated = allocated_quantity > quantity
    stock.save!
    stock
  end

  describe "creation" do
    it "records the full quantity as expired for a past expiry date" do
      stock = create_lot(code: "SKU-SYNC-PAST", quantity: 10, expiry_date: Date.new(2026, 12, 9))

      expect(stock.expired_quantity).to eq(10)
      expect(stock.allocatable_quantity).to eq(0)
    end

    it "records zero for today, future and no expiry dates" do
      today = create_lot(code: "SKU-SYNC-TODAY", quantity: 5, expiry_date: Date.new(2026, 12, 10))
      future = create_lot(code: "SKU-SYNC-FUTURE", quantity: 5, expiry_date: Date.new(2026, 12, 11))
      none = create_lot(code: "SKU-SYNC-NONE", quantity: 5, expiry_date: nil)

      expect([ today, future, none ].map(&:expired_quantity)).to eq([ 0, 0, 0 ])
    end

    it "keeps an explicitly given expired quantity" do
      stock = create_lot(code: "SKU-SYNC-EXPLICIT", quantity: 10,
                         expiry_date: Date.new(2026, 12, 9), expired_quantity: 4)

      expect(stock.expired_quantity).to eq(4)
    end
  end

  describe "quantity and expiry changes" do
    it "syncs to the full remaining quantity when an expired lot grows or shrinks" do
      stock = create_lot(code: "SKU-SYNC-QTY", quantity: 10,
                         expiry_date: Date.new(2026, 12, 9), expired_quantity: 4)

      stock.update!(quantity: 15)
      expect(stock.expired_quantity).to eq(15)

      stock.update!(quantity: 6)
      expect(stock.expired_quantity).to eq(6)
    end

    it "clears a stale expired quantity when a non-expired lot changes" do
      stock = create_lot(code: "SKU-SYNC-STALE", quantity: 10,
                         expiry_date: Date.new(2027, 3, 31), expired_quantity: 4)

      stock.update!(quantity: 12)
      expect(stock.expired_quantity).to eq(0)
    end

    it "syncs when the expiry date moves across today in either direction" do
      stock = create_lot(code: "SKU-SYNC-EXPIRY", quantity: 10,
                         expiry_date: Date.new(2027, 3, 31))

      stock.update!(expiry_date: Date.new(2026, 12, 9))
      expect(stock.expired_quantity).to eq(10)

      stock.update!(expiry_date: Date.new(2027, 3, 31))
      expect(stock.expired_quantity).to eq(0)

      stock.update!(expiry_date: Date.new(2026, 12, 9))
      stock.update!(expiry_date: nil)
      expect(stock.expired_quantity).to eq(0)
    end

    it "does not sync on an allocated-quantity-only change" do
      stock = create_lot(code: "SKU-SYNC-ALLOC", quantity: 10,
                         expiry_date: Date.new(2026, 12, 9), expired_quantity: 4)

      stock.update!(allocated_quantity: 3)
      expect(stock.expired_quantity).to eq(4)
    end

    it "keeps an explicitly assigned expired quantity alongside a quantity change" do
      stock = create_lot(code: "SKU-SYNC-DISPOSE", quantity: 10,
                         expiry_date: Date.new(2026, 12, 9), expired_quantity: 8)

      # 廃棄（Inventory::StockDisposer）の調整パターン: 数量と期限切れ数を同時に指定する
      stock.update!(quantity: 9, expired_quantity: 8)
      expect(stock.expired_quantity).to eq(8)
    end

    it "fires stock.updated when the quantity change also syncs the expired quantity" do
      Webhook.create!(name: "在庫連携", url: "https://example.com/hook",
                      events: %w[stock.updated])
      stock = create_lot(code: "SKU-SYNC-WEBHOOK", quantity: 10,
                         expiry_date: Date.new(2026, 12, 9), expired_quantity: 4)

      expect {
        stock.update!(quantity: 15)
      }.to change { WebhookDelivery.where(event: "stock.updated").count }.by(1)
      expect(stock.expired_quantity).to eq(15)
    end
  end

  describe ".add_to_lot!" do
    it "creates a new lot and reflects the expired quantity immediately" do
      data = create_stocked_product(code: "SKU-SYNC-ADD-NEW", quantity: 0)

      stock = Stock.add_to_lot!(product_variant_id: data[:product].id, shelf_id: shelves(:a001_001).id,
                                expiry_date: Date.new(2026, 12, 9), quantity: 7)

      expect(stock.quantity).to eq(7)
      expect(stock.expired_quantity).to eq(7)
      expect(stock.lot_number).to be_present
    end

    it "merges into the existing lot and reflects the expired quantity immediately" do
      existing = create_lot(code: "SKU-SYNC-ADD-MERGE", quantity: 5,
                            expiry_date: Date.new(2026, 12, 9), expired_quantity: 5)

      stock = Stock.add_to_lot!(product_variant_id: existing.product_variant_id, shelf_id: existing.shelf_id,
                                expiry_date: Date.new(2026, 12, 9), quantity: 6)

      expect(stock).to eq(existing)
      expect(stock.quantity).to eq(11)
      expect(stock.expired_quantity).to eq(11)
    end

    it "can add to a lot whose quantity is below the allocated quantity when allowed" do
      existing = create_lot(code: "SKU-SYNC-ADD-BELOW", quantity: 2,
                            expiry_date: Date.new(2026, 12, 9), expired_quantity: 2,
                            allocated_quantity: 5)

      stock = Stock.add_to_lot!(product_variant_id: existing.product_variant_id, shelf_id: existing.shelf_id,
                                expiry_date: Date.new(2026, 12, 9), quantity: 1,
                                allow_quantity_below_allocated: true)

      expect(stock.quantity).to eq(3)
      expect(stock.expired_quantity).to eq(3)
    end

    it "raises RecordInvalid for an invalid new lot" do
      data = create_stocked_product(code: "SKU-SYNC-ADD-INVALID", quantity: 0)

      expect {
        Stock.add_to_lot!(product_variant_id: data[:product].id, shelf_id: shelves(:a001_001).id,
                          expiry_date: nil, quantity: nil)
      }.to raise_error(ActiveRecord::RecordInvalid)
    end
  end
end
