# frozen_string_literal: true

require "rails_helper"

# 在庫移動の複合条件（C2相当）: 引当済み数 × 期限切れ数の組み合わせで
# 移動上限（引当可能数 = 在庫数 − 引当済み数 − 期限切れ数、0未満は0）の
# 境界を固定する。基本の検証は stock_transfer_spec が担う。
RSpec.describe "Inventory::StockTransfer combinations" do
  # メイン倉庫の棚に、指定した賞味期限・引当済み数・期限切れ数の在庫を持つ商品を作る
  def stocked(code:, quantity:, expiry_date: nil, allocated_quantity: 0, expired_quantity: 0)
    data = create_stocked_product(code: code, quantity: quantity, shelf: shelves(:a002_001))
    data[:stock].update!(expiry_date: expiry_date,
                         allocated_quantity: allocated_quantity,
                         expired_quantity: expired_quantity)
    data
  end

  it "moves up to the quantity minus the expired quantity and rejects one more" do
    travel_to Date.new(2026, 12, 10) do
      # 期限切れロットへ期限後に追加入庫した等で、期限切れ数が残数の一部だけの状態
      data = stocked(code: "SKU-TRF-EXP-ONLY", quantity: 10,
                     expiry_date: Date.new(2026, 12, 9), expired_quantity: 4)
      source = data[:stock]

      expect {
        Inventory::StockTransfer.new(source).call(destination_shelf: shelves(:a001_001), quantity: 7)
      }.to raise_error(Inventory::StockTransfer::ExceedsTransferable, /移動可能数は6個まで.*期限切れ数4/)
      expect(source.reload.quantity).to eq(10)

      destination = Inventory::StockTransfer.new(source).call(destination_shelf: shelves(:a001_001),
                                                       quantity: 6)

      # 移動元には期限切れ分だけが残り、期限切れ数自体は移動で増減しない
      expect(source.reload.quantity).to eq(4)
      expect(source.expired_quantity).to eq(4)
      expect(source.allocatable_quantity).to eq(0)
      # 移動先は同じ賞味期限で新規作成され、期限切れ数は即時反映される
      # （残数全量が期限切れ数。翌朝の再計算でも同じ結果になる）
      expect(destination.quantity).to eq(6)
      expect(destination.expiry_date).to eq(Date.new(2026, 12, 9))
      expect(destination.expired_quantity).to eq(6)

      Inventory::ExpiredStockRefresher.call
      expect(destination.reload.expired_quantity).to eq(6)
      expect(source.reload.expired_quantity).to eq(4)
    end
  end

  it "subtracts both the allocated and expired quantities at the boundary" do
    travel_to Date.new(2026, 12, 10) do
      data = stocked(code: "SKU-TRF-ALLOC-EXP", quantity: 10,
                     expiry_date: Date.new(2026, 12, 9),
                     allocated_quantity: 3, expired_quantity: 4)
      source = data[:stock]

      expect {
        Inventory::StockTransfer.new(source).call(destination_shelf: shelves(:a001_001), quantity: 4)
      }.to raise_error(Inventory::StockTransfer::ExceedsTransferable, /移動可能数は3個まで/)
      expect(source.reload.quantity).to eq(10)
      expect(Stock.find_by(product_variant: data[:product], shelf: shelves(:a001_001))).to be_nil

      Inventory::StockTransfer.new(source).call(destination_shelf: shelves(:a001_001), quantity: 3)

      # 移動元は引当済み数 + 期限切れ数ちょうどまで減る。
      # 期限切れロットの残数は全量が期限切れ数として即時反映される
      expect(source.reload.quantity).to eq(7)
      expect(source.allocated_quantity).to eq(3)
      expect(source.expired_quantity).to eq(7)
      expect(source.allocatable_quantity).to eq(0)
    end
  end

  it "moves nothing when the allocated and expired quantities cover the whole stock" do
    travel_to Date.new(2026, 12, 10) do
      # 引当済み数 + 期限切れ数 = 在庫数
      covered = stocked(code: "SKU-TRF-COVERED", quantity: 10,
                        expiry_date: Date.new(2026, 12, 9),
                        allocated_quantity: 6, expired_quantity: 4)
      # 引当後に期限が切れ、期限切れ数が残数全量になった状態（合計が在庫数を超える）
      over = stocked(code: "SKU-TRF-OVER", quantity: 10,
                     expiry_date: Date.new(2026, 12, 9),
                     allocated_quantity: 8, expired_quantity: 10)

      [ covered, over ].each do |data|
        expect {
          Inventory::StockTransfer.new(data[:stock]).call(destination_shelf: shelves(:a001_001),
                                                    quantity: 1)
        }.to raise_error(Inventory::StockTransfer::ExceedsTransferable, /移動可能数は0個まで/)
        expect(data[:stock].reload.quantity).to eq(10)
      end
    end
  end

  it "cannot move a fully expired lot at all" do
    travel_to Date.new(2026, 12, 10) do
      data = stocked(code: "SKU-TRF-FULLY-EXPIRED", quantity: 10,
                     expiry_date: Date.new(2026, 12, 9), expired_quantity: 10)

      expect {
        Inventory::StockTransfer.new(data[:stock]).call(destination_shelf: shelves(:a001_001),
                                                  quantity: 1)
      }.to raise_error(Inventory::StockTransfer::ExceedsTransferable, /移動可能数は0個まで/)
      expect(data[:stock].reload.quantity).to eq(10)
      expect(Stock.find_by(product_variant: data[:product], shelf: shelves(:a001_001))).to be_nil
    end
  end

  it "merges into the destination lot of the same expiry and reflects its expired quantity immediately" do
    travel_to Date.new(2026, 12, 10) do
      data = stocked(code: "SKU-TRF-MERGE", quantity: 10,
                     expiry_date: Date.new(2026, 12, 9), expired_quantity: 4)
      destination = Stock.create!(product_variant: data[:product], shelf: shelves(:a001_001),
                                  quantity: 5, expiry_date: Date.new(2026, 12, 9),
                                  expired_quantity: 5)

      result = Inventory::StockTransfer.new(data[:stock]).call(destination_shelf: shelves(:a001_001),
                                                         quantity: 6)

      expect(result).to eq(destination)
      expect(destination.reload.quantity).to eq(11)
      # 移動先の期限切れ数は合算後の残数全量へ即時反映される
      # （翌朝の再計算でも同じ結果になる）
      expect(destination.expired_quantity).to eq(11)
      Inventory::ExpiredStockRefresher.call
      expect(destination.reload.expired_quantity).to eq(11)
      expect(data[:stock].reload.expired_quantity).to eq(4)
    end
  end

  it "moves the full quantity for lots expiring today or later and for no-expiry lots" do
    travel_to Date.new(2026, 12, 10) do
      today = stocked(code: "SKU-TRF-TODAY", quantity: 5, expiry_date: Date.new(2026, 12, 10))
      future = stocked(code: "SKU-TRF-FUTURE", quantity: 5, expiry_date: Date.new(2026, 12, 11))
      no_expiry = stocked(code: "SKU-TRF-NONE", quantity: 5, expiry_date: nil)

      [ today, future, no_expiry ].each do |data|
        destination = Inventory::StockTransfer.new(data[:stock]).call(
          destination_shelf: shelves(:a001_001), quantity: 5
        )
        expect(data[:stock].reload.quantity).to eq(0)
        expect(destination.quantity).to eq(5)
        expect(destination.expiry_date).to eq(data[:stock].expiry_date)
        expect(destination.expired_quantity).to eq(0)
      end
    end
  end
end
