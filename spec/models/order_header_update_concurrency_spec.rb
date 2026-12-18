# frozen_string_literal: true

require "rails_helper"

# APIの明細なし更新（Order#update_header）の並行実行テスト。
# 使用ポイントの差分精算は読み込み時点の used_points_was から計算する
# ため、ロックなしで同じ変更を並行実行すると差分を二重に精算して
# しまう。注文行ロックで直列化し、後続はDBの最新値から差分ゼロに
# なることを確認する。キャンセルとの同時実行でもロック順
# （注文→顧客）が同じでデッドロックせず、返還が1回だけになることも
# 固定する。スレッドから互いのコミットが見える必要があるため、
# トランザクションフィクスチャは使わず後片付けする。
RSpec.describe "order header update under concurrency" do
  self.use_transactional_tests = false

  before { @suffix = SecureRandom.hex(4).upcase }

  after do
    order_ids = Order.where("order_number LIKE ?", "CONC19-#{@suffix}%").ids
    transaction_ids = PointTransaction.where(order_id: order_ids).ids
    PointLotConsumption.where(point_transaction_id: transaction_ids).delete_all
    PointTransaction.where(id: transaction_ids).delete_all
    OrderLine.where(order_id: order_ids).delete_all
    Order.where(id: order_ids).delete_all
    customer_ids = Customer.where("code LIKE ?", "CONC19-#{@suffix}%").ids
    lot_ids = PointLot.where(customer_id: customer_ids).ids
    PointLotConsumption.where(point_lot_id: lot_ids).delete_all
    PointLot.where(id: lot_ids).delete_all
    PointTransaction.where(customer_id: customer_ids).delete_all
    Customer.where(id: customer_ids).delete_all
    product_ids = Product.where("code LIKE ?", "CONC19-#{@suffix}%").ids
    variant_ids = ProductVariant.where(product_id: product_ids).ids
    ProductRegistry.where(product_variant_id: variant_ids).delete_all
    ProductVariantStock.where(product_variant_id: variant_ids).delete_all
    ProductVariant.where(id: variant_ids).delete_all
    Product.where(id: product_ids).delete_all
  end

  # 2スレッドで操作を同時に実行する。prepare は各スレッドで開始前に
  # 実行され（対象の読み込みなど）、両スレッドが読み込みを終えてから
  # 一斉に operation を実行する。戻り値は [[:ok, 結果] / [:error, 例外クラス]]
  def run_concurrently(prepare:, operations:)
    ready = Queue.new
    go = Queue.new
    threads = operations.map do |operation|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          context = prepare.call
          ready << true
          go.pop
          begin
            [ :ok, operation.call(context) ]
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

  # 残高500ptの顧客と、税込1,100円の商品で使用ポイント100ptの注文
  # （登録直後の残高は400pt）
  def build_order
    customer = Customer.create!(code: "CONC19-#{@suffix}-CUS", name: "並行テスト顧客",
                                point_balance: 500)
    product = create_product(code: "CONC19-#{@suffix}-P", name: "並行テスト商品",
                              category: "テスト", weight_grams: 100, packing_type: "small",
                              price: 1000, tax_rate: 10)
    order = Order.new(payment_method: "credit_card", customer: customer, used_points: 100,
                      order_number: "CONC19-#{@suffix}-ORD",
                      recipient_name: "並行太郎", recipient_address: "東京都千代田区1-1-1",
                      delivery_date: Date.current + 7, status: "pending")
    order.build_lines([ { product_variant_id: product.id, quantity: 1 } ])
    order.save!
    [ customer, order ]
  end

  it "settles the used-points difference only once for concurrent identical updates" do
    customer, order = build_order

    results = run_concurrently(
      prepare: -> { Order.find(order.id) },
      operations: [
        ->(loaded) { loaded.update_header(used_points: 300) },
        ->(loaded) { loaded.update_header(used_points: 300) }
      ]
    )

    expect(results).to all(eq([ :ok, true ]))
    expect(order.reload.used_points).to eq(300)
    # 差分200ptは1回だけ引かれる（500 - 100 - 200 = 200）
    expect(customer.reload.point_balance).to eq(200)
    ledger = PointTransaction.where(order_id: order.id).order(:id).pluck(:kind, :points)
    expect(ledger).to eq([ [ "redeemed", 100 ], [ "redeemed", 200 ] ])
  end

  it "does not deadlock or double-refund when update and cancel run concurrently" do
    customer, order = build_order

    results = run_concurrently(
      prepare: -> { Order.find(order.id) },
      operations: [
        ->(loaded) { loaded.update_header(used_points: 300) },
        ->(loaded) { loaded.cancel! }
      ]
    )

    expect(results.map(&:first)).to all(eq(:ok))
    expect(order.reload.status).to eq("cancelled")
    # どちらが先でも、使った分は全額戻って残高は元の500ptに戻る
    expect(customer.reload.point_balance).to eq(500)
    refunded = PointTransaction.where(order_id: order.id, kind: "refunded").sum(:points)
    redeemed = PointTransaction.where(order_id: order.id, kind: "redeemed").sum(:points)
    expect(refunded).to eq(redeemed)
  end
end
