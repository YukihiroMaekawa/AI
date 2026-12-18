# frozen_string_literal: true

require "rails_helper"

# クーポンの二重利用防止（並行実行）。同じ顧客が同じクーポン商品を含む
# 注文を同時に2件登録しても、成功するのは1件だけであることを確認する。
# スレッドから互いのコミットが見える必要があるため、トランザクション
# フィクスチャは使わず、作ったレコードは after で片付ける。
RSpec.describe "coupon use under concurrency" do
  self.use_transactional_tests = false

  before { @suffix = SecureRandom.hex(4).upcase }

  after do
    order_ids = Order.where("order_number LIKE ?", "CPNC-#{@suffix}%").ids
    OrderLine.where(order_id: order_ids).delete_all
    Order.where(id: order_ids).delete_all
    coupon_ids = Coupon.where("code LIKE ?", "CPNC-#{@suffix}%").ids
    ProductVariantCoupon.where(coupon_id: coupon_ids).delete_all
    CouponCustomer.where(coupon_id: coupon_ids).delete_all
    Coupon.where(id: coupon_ids).delete_all
    product_ids = Product.where("code LIKE ?", "CPNC-#{@suffix}%").ids
    variant_ids = ProductVariant.where(product_id: product_ids).ids
    ProductVariantCoupon.where(product_variant_id: variant_ids).delete_all
    ProductVariantStock.where(product_variant_id: variant_ids).delete_all
    ProductRegistry.where(product_variant_id: variant_ids).delete_all
    ProductVariant.where(id: variant_ids).delete_all
    Product.where(id: product_ids).delete_all
    customer_ids = Customer.where("code LIKE ?", "CPNC-#{@suffix}%").ids
    CouponCustomer.where(customer_id: customer_ids).delete_all
    Customer.where(id: customer_ids).delete_all
  end

  it "registering two orders with the same coupon concurrently succeeds only once" do
    customer = Customer.create!(code: "CPNC-#{@suffix}-CUS", name: "並行クーポン顧客")
    item = create_product(code: "CPNC-#{@suffix}-ITEM", name: "通常商品", category: "食品",
                           weight_grams: 100, packing_type: "small", price: 1000, tax_rate: 10)
    coupon_product = create_product(code: "CPNC-#{@suffix}-CP", name: "クーポン商品",
                                     category: "クーポン", weight_grams: 1,
                                     packing_type: "small", price: 0, tax_rate: 10,
                                     coupon: true)
    coupon = Coupon.create!(code: "CPNC-#{@suffix}-CPN", name: "並行クーポン",
                            discount_type: "fixed", discount_value: 500,
                            starts_on: Time.zone.today - 1, all_customers: true)
    ProductVariantCoupon.create!(product_variant: coupon_product, coupon: coupon)

    ready = Queue.new
    go = Queue.new
    threads = 2.times.map do |index|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          order = Order.new(payment_method: "credit_card", order_number: "CPNC-#{@suffix}-ORD-#{index}",
                            customer_id: customer.id, recipient_name: "山田太郎",
                            recipient_address: "東京都千代田区1-1-1",
                            delivery_date: Time.zone.today + 7)
          order.build_lines([ { product_variant_id: item.id, quantity: 1 },
                              { product_variant_id: coupon_product.id, quantity: 1 } ])
          ready << true
          go.pop
          order.save
        end
      end
    end
    2.times { ready.pop }
    2.times { go << true }
    results = threads.map(&:value)

    expect(results.count(true)).to eq(1)
    expect(OrderLine.where(coupon_id: coupon.id).count).to eq(1)
  end
end
