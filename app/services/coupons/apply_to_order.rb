# frozen_string_literal: true

# 注文登録（・明細差し替え）時にクーポン対象の明細へクーポンを確定する。
#
# - クーポン対象の明細は、登録時点で有効な紐付けクーポンを確定し、
#   番号・定額/定率・割引額を明細へスナップショットする
# - 明細ごとの確定と検証（対象顧客・利用済み）は Coupons::LineResolver
#   が担い、エラーは注文に付けて保存を止める。その旨が画面・API・CSVの
#   エラーとして伝わる
# - 割引額は税込合計に対する定額/定率（Coupons::DiscountCalculator が正）。
#   複数のクーポンがある場合は明細順に残額へ適用する
# - lock: true（保存直前）では顧客行とクーポン行をID順にロックしてから
#   再確認するため、同時登録でも二重利用は通らない
#   （docs/audit-checklist.md の排他の観点）
class Coupons::ApplyToOrder
  def self.call(order, lock: false, today: Time.zone.today)
    new(order, lock: lock, today: today).call
  end

  def initialize(order, lock:, today:)
    @order = order
    @lock = lock
    @today = today
  end

  def call
    lines = @order.order_lines.to_a
    # 明細が作り直されていない更新（ステータス遷移など）は確定済みのまま
    return true if @order.persisted? && lines.none?(&:new_record?)

    relevant = lines.select { |line| coupon_line?(line) }
    clear_non_coupon_lines(lines - relevant)
    return true if relevant.empty?
    return false unless check_order_state
    return false if @order.customer.nil?

    lock_rows(relevant) if @lock
    gross = gross_total(lines)
    return false if gross.nil?

    apply(relevant, gross)
  end

  private

  def coupon_line?(line)
    line.coupon_id.present? || line.coupon_code.present? ||
      line.product_variant&.product_registry&.coupon?
  end

  def clear_non_coupon_lines(lines)
    lines.each do |line|
      line.coupon_id = nil
      line.coupon_code = nil
      line.coupon_discount_type = nil
      line.coupon_discount_value = nil
      line.coupon_discount_amount = 0
    end
  end

  def check_order_state
    return true unless @order.cancelled?

    add_error("キャンセル済みの注文ではクーポンを使えません")
    false
  end

  # ロック順は顧客行 → クーポン行（ID順）で統一する
  def lock_rows(relevant)
    @order.customer.lock!
    coupon_ids = relevant.filter_map(&:coupon_id).uniq.sort
    Coupon.where(id: coupon_ids).order(:id).lock.load if coupon_ids.any?
  end

  # 税込合計（割引前）。価格未設定の明細があると割引額が決められないため
  # エラーにする。単価スナップショットがまだ写っていない明細は
  # 商品マスターの現在価格で見る（OrderLine の snapshot_price と同じ値）
  def gross_total(lines)
    amounts = lines.map { |line| effective_amount(line) }
    if amounts.any?(&:nil?)
      add_error("価格が未設定の商品を含む注文ではクーポンを使えません")
      return nil
    end

    tax_lines = lines.zip(amounts).map do |line, amount|
      Struct.new(:amount, :tax_rate).new(amount, effective_tax_rate(line))
    end
    amounts.sum + TaxCalculator.tax_total(tax_lines)
  end

  def effective_amount(line)
    unit_price = line.unit_price || line.product_variant&.price
    return nil if unit_price.nil?

    line.quantity.to_i * unit_price
  end

  def effective_tax_rate(line)
    line.tax_rate || line.product_variant&.tax_rate || TaxCalculator::RATES.first
  end

  def apply(relevant, gross)
    remaining = gross
    seen_coupon_ids = []
    relevant.each do |line|
      coupon = Coupons::LineResolver.call(order: @order, line: line, today: @today)
      return false if coupon == :error

      if coupon && seen_coupon_ids.include?(coupon.id)
        add_error("クーポン「#{coupon.code}」は1顧客あたり1回までです")
        return false
      end
      seen_coupon_ids << coupon.id if coupon

      discount = Coupons::DiscountCalculator.amount(
        line.coupon_discount_type, line.coupon_discount_value, remaining
      )
      line.coupon_discount_amount = discount
      remaining -= discount
    end
    true
  end

  def add_error(message)
    @order.errors.add(:order_lines, message)
  end
end
