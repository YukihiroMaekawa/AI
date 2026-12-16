# frozen_string_literal: true

require "rails_helper"

# 発注番号の採番が同時登録でも重複しないことを確認する。
# maximum(:id)+1 採番では同時登録で同じ番号になり、一意制約違反で
# 500 になっていた。スレッドから互いのコミットが見える必要があるため、
# トランザクションフィクスチャは使わず後片付けする。
RSpec.describe "purchase order number under concurrency" do
  self.use_transactional_tests = false

  after do
    ids = PurchaseOrder.where(supplier: suppliers(:sup_one),
                              order_date: Date.new(2026, 12, 11)).ids
    PurchaseOrderLine.where(purchase_order_id: ids).delete_all
    PurchaseOrder.where(id: ids).delete_all
  end

  def create_purchase_order
    purchase_order = PurchaseOrder.new(
      supplier: suppliers(:sup_one), warehouse: warehouses(:main),
      order_date: Date.new(2026, 12, 11), desired_delivery_date: Date.new(2026, 12, 18)
    )
    purchase_order.build_lines(
      [ { product_variant_id: product_variants(:one).id, quantity: 1, unit_price: 100, tax_rate: 10 } ]
    )
    purchase_order.save!
    purchase_order.order_number
  end

  it "assigns unique numbers to concurrently created purchase orders" do
    ready = Queue.new
    go = Queue.new
    threads = Array.new(4) do
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          ready << true
          go.pop
          begin
            [ :ok, create_purchase_order ]
          rescue StandardError => e
            [ :error, e.class ]
          end
        end
      end
    end
    4.times { ready.pop }
    4.times { go << true }
    results = threads.map(&:value)

    expect(results.map(&:first)).to all(eq(:ok))
    numbers = results.map(&:last)
    expect(numbers.uniq.size).to eq(4)
    expect(numbers).to all(match(/\APO-20261211-\d{6}\z/))
  end
end
