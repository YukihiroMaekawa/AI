# frozen_string_literal: true

require "rails_helper"

# 期限切れ再計算の複合条件（C2相当）: 期限の境界日 × 既存の期限切れ数の残存、
# 引当済みとの併存、複数ロットの選択的更新を固定する。
# 基本の検証は expired_stock_refresher_spec が担う。
RSpec.describe "Inventory::ExpiredStockRefresher combinations" do
  def create_stock(expiry_date:, quantity: 10, expired_quantity: 0, allocated_quantity: 0)
    data = create_stocked_product(code: "SKU-EXC-#{SecureRandom.hex(2).upcase}", quantity: quantity,
                                  allocated_quantity: allocated_quantity)
    data[:stock].update!(expiry_date: expiry_date, expired_quantity: expired_quantity)
    data[:stock]
  end

  it "clears a stale expired quantity on the expiry date itself (today is not expired)" do
    travel_to Date.new(2026, 12, 10) do
      stock = create_stock(expiry_date: Date.new(2026, 12, 10), expired_quantity: 5)

      Inventory::ExpiredStockRefresher.call

      expect(stock.reload.expired_quantity).to eq(0)
      expect(stock.quantity).to eq(10)
    end
  end

  it "does not write to lots expiring today at all" do
    travel_to Date.new(2026, 12, 10) do
      stock = create_stock(expiry_date: Date.new(2026, 12, 10))
      AuditLog.delete_all

      # 期限当日のロットは期限切れ側にもリセット側にも該当せず、書き込み自体が
      # 発生しないこと。本番ジョブと同じ監査文脈で実行し、変更行の有無で見る
      # （travel_to で時刻が凍るため updated_at では書き込みを検出できない）
      AuditContext.set(channel: "batch", feature: "stocks", action: "refresh") do
        Inventory::ExpiredStockRefresher.call
      end

      expect(AuditLog.where(subject_type: "Stock", subject_id: stock.id)).to be_empty
      expect(stock.reload.expired_quantity).to eq(0)
    end
  end

  it "marks the full remaining quantity of a partially allocated expired lot" do
    travel_to Date.new(2026, 12, 10) do
      stock = create_stock(expiry_date: Date.new(2026, 12, 1), quantity: 10, allocated_quantity: 4)

      Inventory::ExpiredStockRefresher.call

      stock.reload
      expect(stock.expired_quantity).to eq(10)
      # 引当可能数 = 10 - 4 - 10 → 0（期限切れ分は引当済み分より優先して差し引かれる）
      expect(stock.allocatable_quantity).to eq(0)
    end
  end

  it "updates only the expired lot of a product and resets a stale count on the fresh lot" do
    travel_to Date.new(2026, 12, 10) do
      data = create_stocked_product(code: "SKU-EXC-MULTI", quantity: 7)
      product = data[:product]
      expired_lot = data[:stock]
      expired_lot.update!(expiry_date: Date.new(2026, 12, 1))
      fresh_lot = Stock.create!(product_variant: product, shelf: shelves(:a001_002), quantity: 9,
                                expiry_date: Date.new(2027, 6, 30))
      fresh_lot.update!(expired_quantity: 3) # 未来の期限なのに残っている古い期限切れ数

      Inventory::ExpiredStockRefresher.call

      expect(expired_lot.reload.expired_quantity).to eq(7)
      expect(fresh_lot.reload.expired_quantity).to eq(0)
      expect(fresh_lot.quantity).to eq(9)
    end
  end
end
