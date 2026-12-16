# frozen_string_literal: true

# クーポンの照会（番号・割引・期間・対象・紐付け商品・利用件数）。
# 対象顧客は顧客コードだけを返し、個人情報は含めない。
class AiAssistant::Tools::Coupons < AiAssistant::Tools::Base
  def self.definition
    {
      name: "coupons",
      description: "クーポンの一覧を照会する（クーポン番号・名称・定額/定率の割引・" \
                   "有効期間・状態・対象顧客・紐付いたクーポン対象・利用件数。" \
                   "keyword で番号・名称を絞り込める）",
      parameters: {
        type: "OBJECT",
        properties: {
          keyword: { type: "STRING", description: "クーポン番号または名称の部分一致" }
        }
      }
    }
  end

  def call
    scope = Coupon.includes(:customers, :product_variants).ordered
    keyword = args["keyword"].to_s.strip
    if keyword.present?
      pattern = "%#{escape_like(keyword)}%"
      scope = scope.where("coupons.code ILIKE :pattern OR coupons.name ILIKE :pattern",
                          pattern: pattern)
    end
    coupons = scope.limit(LIMIT).to_a
    usage_counts = usage_counts(coupons)
    {
      coupon_count: scope.count,
      coupons: coupons.map { |coupon| summary(coupon, usage_counts) }
    }
  end

  private

  def summary(coupon, usage_counts)
    {
      code: coupon.code,
      name: coupon.name,
      discount_label: coupon.discount_label,
      period_label: coupon.period_label,
      status_label: coupon.status_label,
      all_customers: coupon.all_customers,
      customer_codes: coupon.customers.map(&:code),
      sales_codes: coupon.product_variants.map(&:sales_code),
      usage_count: usage_counts.fetch(coupon.id, 0)
    }
  end

  # 利用件数（キャンセル済み注文の分は除く）をまとめて数える
  def usage_counts(coupons)
    OrderLine.joins(:order)
             .where(coupon_id: coupons.map(&:id))
             .where.not(orders: { status: "cancelled" })
             .group(:coupon_id).count
  end
end
