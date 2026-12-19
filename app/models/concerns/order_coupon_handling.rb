# frozen_string_literal: true

# 注文に紐付くクーポンの責務。確定・対象確認・利用済み確認・割引計算は
# Coupons::ApplyToOrder が担い、ここは注文のライフサイクルへの配線だけを持つ。
# 入口（画面・CSV・API）を問わずモデルで担保するため、コールバックで配線する。
# 保存直前は顧客行とクーポン行をロックして再確認し、二重利用を止める。
module OrderCouponHandling
  extend ActiveSupport::Concern

  included do
    validate :apply_coupons
    before_save :lock_and_reapply_coupons
    before_commit :dispatch_coupon_used, on: :create
  end

  private

  def apply_coupons
    Coupons::ApplyToOrder.call(self)
  end

  def lock_and_reapply_coupons
    throw(:abort) unless Coupons::ApplyToOrder.call(self, lock: true)
  end

  # クーポン利用の Webhook 通知（注文登録で確定したときだけ）
  def dispatch_coupon_used
    used = order_lines.select { |line| line.coupon_code.present? }
    return if used.empty?

    Webhooks::Dispatcher.call(
      event: "coupon.used",
      data: Api::V1::OrderSerializer.new(self).as_json.merge(
        coupons: used.map do |line|
          { coupon_code: line.coupon_code, sales_code: line.product_variant.sales_code,
            discount_amount: line.coupon_discount_amount }
        end
      ),
      subject_label: Webhooks::Payload.subject_label(self)
    )
  end
end
