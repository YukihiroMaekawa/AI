# frozen_string_literal: true

# 注文明細1行のクーポン確定と検証。
#
# - 新規明細は登録時点で有効な紐付けクーポンを確定し、番号・定額/定率を
#   明細へスナップショットする
# - 確定済みスナップショット（注文編集で引き継いだもの）は期間を再確認せず、
#   対象顧客・利用済み（1顧客1回まで）だけ確認する
# - 検証エラーは注文に付けて :error を返す。割引額の計算と明細順の適用は
#   Coupons::ApplyToOrder が担う
class Coupons::LineResolver
  def self.call(order:, line:, today: Time.zone.today)
    new(order: order, line: line, today: today).call
  end

  def initialize(order:, line:, today:)
    @order = order
    @line = line
    @today = today
  end

  # 戻り値は Coupon（本体が削除済みのスナップショットは nil）、
  # エラー時は :error
  def call
    return resolve_snapshot if @line.coupon_code.present? && !newly_resolved?

    coupon = applicable_coupon
    return :error unless coupon
    return :error unless check_eligible_and_unused(coupon)

    snapshot!(coupon)
    coupon
  end

  private

  def snapshot!(coupon)
    @line.coupon_id = coupon.id
    @line.coupon_code = coupon.code
    @line.coupon_discount_type = coupon.discount_type
    @line.coupon_discount_value = coupon.discount_value
    @line.instance_variable_set(:@coupon_newly_resolved, true)
  end

  def resolve_snapshot
    coupon = @line.coupon_id.present? ? Coupon.find_by(id: @line.coupon_id) : nil
    return nil if coupon.nil?
    return :error unless check_eligible_and_unused(coupon)

    coupon
  end

  def newly_resolved?
    @line.instance_variable_get(:@coupon_newly_resolved) == true
  end

  # 登録時点で有効な紐付けクーポン。期間重複が禁止されているため最大1件
  def applicable_coupon
    coupon = @line.product_variant.product_variant_coupons.includes(:coupon).map(&:coupon)
                  .select { |candidate| candidate.active_on?(@today) }
                  .min_by { |candidate| [ candidate.starts_on, candidate.id ] }
    return coupon if coupon

    add_error("商品「#{@line.product_variant.label}」に適用できるクーポンがありません" \
              "（有効期間内のクーポンが紐付いていません）")
    nil
  end

  def check_eligible_and_unused(coupon)
    unless coupon.eligible_customer?(@order.customer)
      add_error("クーポン「#{coupon.code}」はこの顧客には適用できません")
      return false
    end
    if coupon.used_by?(@order.customer, excluding_order_id: @order.id)
      add_error("クーポン「#{coupon.code}」は利用済みです（1顧客あたり1回まで）")
      return false
    end
    true
  end

  def add_error(message)
    @order.errors.add(:order_lines, message)
  end
end
