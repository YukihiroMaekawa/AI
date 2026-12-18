# frozen_string_literal: true

# クーポン適用スペックの共通準備（顧客・商品・クーポン・注文の組み立て）。
# 金額C2（coupon_application_spec.rb）、注文編集・マスター検証
# （coupon_application_edit_spec.rb）、表示・検索（coupon_display_spec.rb）で共用する。
module CouponApplicationHelpers
  def self.included(base)
    base.let(:today) { Time.zone.today }
    base.let(:customer) { customers(:cus_one) }
    base.let(:other_customer) { customers(:cus_two) }
    base.let(:item) do
      create_product(code: "CPN-ITEM", name: "通常商品", category: "食品",
                      weight_grams: 100, packing_type: "small", price: 1000, tax_rate: 10)
    end
    base.let(:coupon_product) do
      create_product(code: "CPN-PRODUCT", name: "クーポン商品", category: "クーポン",
                      weight_grams: 1, packing_type: "small", price: 0, tax_rate: 10,
                      coupon: true)
    end
  end

  def create_coupon(code: "CPN-1", discount_type: "fixed", discount_value: 500,
                    starts_on: today - 1, ends_on: nil, all_customers: true,
                    target_customers: [], link: true)
    coupon = Coupon.create!(code: code, name: "テストクーポン",
                            discount_type: discount_type, discount_value: discount_value,
                            starts_on: starts_on, ends_on: ends_on,
                            all_customers: all_customers)
    target_customers.each do |target|
      CouponCustomer.create!(coupon: coupon, customer: target)
    end
    ProductVariantCoupon.create!(product_variant: coupon_product, coupon: coupon) if link
    coupon
  end

  def build_order(number:, customer: self.customer, quantity: 2, coupon_quantity: 1,
                  with_coupon: true, status: "pending")
    order = Order.new(payment_method: "credit_card", order_number: number, customer: customer,
                      recipient_name: "山田太郎", recipient_address: "東京都千代田区1-1-1",
                      delivery_date: today + 7, status: status)
    lines = [ { product_variant_id: item.id, quantity: quantity } ]
    lines << { product_variant_id: coupon_product.id, quantity: coupon_quantity } if with_coupon
    order.build_lines(lines)
    order
  end

  def coupon_line(order)
    order.order_lines.find { |line| line.product_variant_id == coupon_product.id }
  end
end
