# frozen_string_literal: true

# 注文登録・編集画面のポイント表示（残高・期限・利用可能上限・
# 付与見込み）のサーバー側計算。フロントに金額計算を持たせないため、
# 明細（販売用商品CD×個数）と使用ポイントの入力値から、クーポン割引後の
# 注文金額を登録時と同じ経路（Coupons::ApplyToOrder +
# Orders::OrderAmount）で求める。
#
# 編集画面では order に編集中の注文を渡す。現在の使用ポイントは
# 既に残高から差し引き済みのため、利用可能ポイントにはその分を
# 足し戻し、明細の単価・クーポンのスナップショットも引き継ぐ
# （Order#update_with_lines と同じ引き継ぎ）。
class Orders::PointPreview
  def self.call(customer:, lines:, used_points:, order: nil)
    new(customer: customer, lines: lines, used_points: used_points, order: order).call
  end

  def initialize(customer:, lines:, used_points:, order: nil)
    @customer = customer
    @lines = lines
    @used_points = used_points.to_i
    @order = order
  end

  def call
    amount = amount_calculation
    total_before_points = amount&.total_before_points
    {
      customer_id: @customer.id,
      point_balance: @customer.point_balance,
      current_used_points: current_used_points,
      available_points: available_points,
      expiring_soon_points: @customer.expiring_soon_points,
      expiring_soon_days: PointLot::EXPIRING_SOON_DAYS,
      nearest_point_expires_on: @customer.nearest_point_expires_on&.iso8601,
      rank_label: rank_info[:rank_label],
      point_rate_percent: rank_info[:point_rate_percent],
      total_before_points: total_before_points,
      usable_limit: usable_limit(total_before_points),
      earned_points_estimate: earned_points_estimate(amount)
    }
  end

  private

  def current_used_points
    @order&.used_points.to_i
  end

  # 使えるポイントの母数。編集中注文の現在の使用分は差し引き済み
  # なので足し戻す（変更後の上限判定と揃える）
  def available_points
    @customer.point_balance + current_used_points
  end

  def usable_limit(total_before_points)
    return nil if total_before_points.nil?

    [ available_points, total_before_points ].min
  end

  # 付与見込み。基礎額はポイント割引後の税込合計で、ランクは
  # 付与時点と同じく当該注文を含む累計で判定する（Earn と揃える）。
  # 金額未確定（価格未設定・明細未入力）なら nil
  def earned_points_estimate(amount)
    total_amount = amount&.total_amount
    return nil if total_amount.nil?

    cumulative = Customers::CustomerRank.cumulative_amount(@customer) + total_amount
    tier = Customers::CustomerRank.tier_for(cumulative)
    total_amount * tier[:point_rate_percent] / 100
  end

  def rank_info
    @rank_info ||= Customers::CustomerRank.info_for(@customer)
  end

  # 入力中の明細から金額計算を作る。販売用商品CD未選択・個数不正の行が
  # ある間は金額未確定として nil を返す（入力途中の表示用）。
  # クーポン割引は未保存の注文へ ApplyToOrder を当てて確定させる
  # （検証エラーは表示に使わない。登録時に改めて弾かれる）
  def amount_calculation
    preview_order = build_preview_order
    return nil if preview_order.nil?

    Coupons::ApplyToOrder.call(preview_order)
    effective_lines = preview_order.order_lines.map do |line|
      OrderPointHandling::EffectiveLine.new(
        unit_price: line.unit_price || line.product_variant&.price,
        tax_rate: line.tax_rate || line.product_variant&.tax_rate,
        quantity: line.quantity,
        coupon_discount_amount: line.coupon_discount_amount
      )
    end
    Orders::OrderAmount.new(effective_lines, used_points: @used_points)
  end

  def build_preview_order
    return nil if @lines.any? { |line| line[:product_variant_id].to_i <= 0 }

    normalized = Order.normalize_lines(@lines)
    return nil if normalized.empty?
    return nil unless normalized.all? { |line| line[:quantity].to_i.positive? }

    variants = ProductVariant.where(id: normalized.map { |line| line[:product_variant_id] }).index_by(&:id)
    return nil unless normalized.all? { |line| variants.key?(line[:product_variant_id].to_i) }

    preview_order = Order.new(id: @order&.id, customer: @customer,
                              used_points: @used_points, status: "pending")
    normalized.each do |line|
      preview_order.order_lines.build(line_attributes(line))
    end
    preview_order
  end

  # 編集中注文にある販売用商品CDは単価・税率・クーポンのスナップショットを
  # 引き継ぐ（保存時の Order#build_lines と同じ値で見積もる）
  def line_attributes(line)
    snapshot = snapshots[line[:product_variant_id].to_i]
    return line unless snapshot

    line.merge(snapshot)
  end

  def snapshots
    @snapshots ||= (@order&.order_lines || []).to_h do |line|
      [ line.product_variant_id,
        { unit_price: line.unit_price, tax_rate: line.tax_rate,
          coupon_id: line.coupon_id, coupon_code: line.coupon_code,
          coupon_discount_type: line.coupon_discount_type,
          coupon_discount_value: line.coupon_discount_value,
          coupon_discount_amount: line.coupon_discount_amount } ]
    end
  end
end
