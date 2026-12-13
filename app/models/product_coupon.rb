# frozen_string_literal: true

# クーポン商品とクーポン情報の紐付け。同じ商品には、期間が重ならなければ
# 複数のクーポンを紐付けられる（注文登録時点で有効なものが確定する）。
class ProductCoupon < ApplicationRecord
  include AuditLoggable

  belongs_to :product
  belongs_to :coupon

  validates :coupon_id, uniqueness: { scope: :product_id }
  validate :product_is_coupon_product
  validate :period_does_not_overlap

  private

  def product_is_coupon_product
    return if product.nil? || product.coupon?

    errors.add(:product, "はクーポンフラグのある商品だけ紐付けできます")
  end

  def period_does_not_overlap
    return if product.nil? || coupon.nil?

    others = product.product_coupons.includes(:coupon)
                    .reject { |link| link.id == id || link.coupon_id == coupon_id }
    return unless others.any? { |link| coupon.period_overlaps?(link.coupon) }

    errors.add(:base, "商品「#{product.label}」で他のクーポンと期間が重なります")
  end
end
