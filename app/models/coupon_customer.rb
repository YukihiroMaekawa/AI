# frozen_string_literal: true

# クーポンの対象顧客（選択した顧客だけが使える場合の紐付け）。
# 全顧客対象のクーポン（Coupon#all_customers）では使わない。
class CouponCustomer < ApplicationRecord
  include AuditLoggable

  belongs_to :coupon
  belongs_to :customer

  validates :customer_id, uniqueness: { scope: :coupon_id }
end
