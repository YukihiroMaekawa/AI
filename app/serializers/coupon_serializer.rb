# frozen_string_literal: true

# クーポン管理画面用の表示整形。割引・期間・状態・対象のラベルは
# サーバー側（モデル）の判定結果を渡し、フロントは表示に徹する。
class CouponSerializer
  def initialize(coupon)
    @coupon = coupon
  end

  def base
    {
      id: @coupon.id,
      code: @coupon.code,
      name: @coupon.name,
      discount_type: @coupon.discount_type,
      discount_type_label: @coupon.discount_type_label,
      discount_value: @coupon.discount_value,
      discount_label: @coupon.discount_label,
      starts_on: @coupon.starts_on&.iso8601,
      ends_on: @coupon.ends_on&.iso8601,
      period_label: @coupon.period_label,
      status_label: @coupon.status_label,
      all_customers: @coupon.all_customers,
      target_label: target_label,
      customer_ids: @coupon.coupon_customers.map(&:customer_id),
      product_variant_ids: @coupon.product_variant_coupons.map(&:product_variant_id),
      product_labels: @coupon.product_variants.map(&:label),
      usage_count: @coupon.usage_count
    }
  end

  # 編集フォーム用。無期限の終了日は入力欄の空文字として渡す
  def form
    base.merge(ends_on: @coupon.ends_on&.iso8601 || "")
  end

  private

  def target_label
    return "全顧客" if @coupon.all_customers?

    labels = @coupon.customers.map(&:label)
    labels.empty? ? "対象顧客なし" : labels.join("、")
  end
end
