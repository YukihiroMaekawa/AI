# frozen_string_literal: true

require "rails_helper"

# 在庫集計（product_variant_stocks）同期とロット合算の並行実行テスト。
# 同じ商品への同時入庫でも、集計がずれたり一意制約違反で落ちたり
# しないことを確認する。スレッドから互いのコミットが見える必要が
# あるため、トランザクションフィクスチャは使わず後片付けする。
RSpec.describe "stock sync under concurrency" do
  self.use_transactional_tests = false

  before { @suffix = SecureRandom.hex(4).upcase }

  after do
    product_ids = Product.where("code LIKE ?", "CONC-#{@suffix}%").ids
    variant_ids = ProductVariant.where(product_id: product_ids).ids
    Stock.where(product_variant_id: variant_ids).delete_all
    ProductVariantStock.where(product_variant_id: variant_ids).delete_all
    ProductRegistry.where(product_variant_id: variant_ids).delete_all
    ProductVariant.where(id: variant_ids).delete_all
    Product.where(id: product_ids).delete_all
  end

  # スレッドごとに操作を割り当て、一斉に実行して結果を返す
  def run_concurrently(operations)
    ready = Queue.new
    go = Queue.new
    threads = operations.map do |operation|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          ready << true
          go.pop
          begin
            operation.call
            [ :ok ]
          rescue StandardError => e
            [ :error, e.class ]
          end
        end
      end
    end
    operations.size.times { ready.pop }
    operations.size.times { go << true }
    threads.map(&:value)
  end

  def build_product
    create_product(code: "CONC-#{@suffix}-P", name: "並行テスト商品",
                    category: "テスト", weight_grams: 100, packing_type: "small")
  end

  it "adding to the same new lot concurrently merges into one lot" do
    product = build_product

    results = run_concurrently([
      -> { Stock.add_to_lot!(product_variant_id: product.id, shelf_id: shelves(:a001_001).id,
                             expiry_date: nil, quantity: 10) },
      -> { Stock.add_to_lot!(product_variant_id: product.id, shelf_id: shelves(:a001_001).id,
                             expiry_date: nil, quantity: 5) }
    ])

    expect(results).to all(eq([ :ok ]))
    stocks = Stock.where(product_variant_id: product.id)
    expect(stocks.count).to eq(1)
    expect(stocks.first.quantity).to eq(15)
    expect(ProductVariantStock.find_by!(product_variant: product, warehouse: warehouses(:main)).quantity).to eq(15)
  end

  it "adding to different shelves concurrently creates one product stock with the total" do
    product = build_product

    results = run_concurrently([
      -> { Stock.add_to_lot!(product_variant_id: product.id, shelf_id: shelves(:a001_001).id,
                             expiry_date: nil, quantity: 10) },
      -> { Stock.add_to_lot!(product_variant_id: product.id, shelf_id: shelves(:a001_002).id,
                             expiry_date: nil, quantity: 5) }
    ])

    expect(results).to all(eq([ :ok ]))
    product_variant_stocks = ProductVariantStock.where(product_variant_id: product.id)
    expect(product_variant_stocks.count).to eq(1)
    expect(product_variant_stocks.first.quantity).to eq(15)
  end

  it "updating different lots concurrently keeps the product stock total" do
    product = build_product
    stock_a = Stock.create!(product_variant: product, shelf: shelves(:a001_001), quantity: 10)
    stock_b = Stock.create!(product_variant: product, shelf: shelves(:a001_002), quantity: 10)

    results = run_concurrently([
      -> { Stock.find(stock_a.id).update!(quantity: 20) },
      -> { Stock.find(stock_b.id).update!(quantity: 30) }
    ])

    expect(results).to all(eq([ :ok ]))
    expect(ProductVariantStock.find_by!(product_variant: product, warehouse: warehouses(:main)).quantity).to eq(50)
  end
end
