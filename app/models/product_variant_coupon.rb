# frozen_string_literal: true

# クーポン対象の販売用商品CDとクーポン情報の紐付け。同じ販売用商品CDには、期間が重ならなければ
# 複数のクーポンを紐付けられる（注文登録時点で有効なものが確定する）。
class ProductVariantCoupon < ApplicationRecord
  include AuditLoggable

  belongs_to :product_variant
  belongs_to :coupon

  validates :coupon_id, uniqueness: { scope: :product_variant_id }
  validate :variant_is_coupon_product
  validate :period_does_not_overlap

  private

  def variant_is_coupon_product
    return if product_variant.nil? || product_variant.product_registry&.coupon?

    errors.add(:product_variant, "はクーポンフラグのある販売用商品CDだけ紐付けできます")
  end

  def period_does_not_overlap
    return if product_variant.nil? || coupon.nil?

    others = product_variant.product_variant_coupons.includes(:coupon)
                    .reject { |link| link.id == id || link.coupon_id == coupon_id }
    return unless others.any? { |link| coupon.period_overlaps?(link.coupon) }

    errors.add(:base, "販売用商品CD「#{product_variant.label}」で他のクーポンと期間が重なります")
  end
end
