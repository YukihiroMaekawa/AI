# frozen_string_literal: true

# 注文登録（・明細差し替え）時にクーポン商品の明細へクーポンを確定する。
#
# - クーポン商品の明細は、登録時点で有効な紐付けクーポンを確定し、
#   番号・定額/定率・割引額を明細へスナップショットする
# - 対象顧客でない場合と、既に使っている場合（1顧客1回まで）は
#   注文にエラーを付けて保存を止める。その旨が画面・API・CSVの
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
    line.coupon_id.present? || line.coupon_code.present? || line.product&.coupon?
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
    unit_price = line.unit_price || line.product&.price
    return nil if unit_price.nil?

    line.quantity.to_i * unit_price
  end

  def effective_tax_rate(line)
    line.tax_rate || line.product&.tax_rate || TaxCalculator::RATES.first
  end

  def apply(relevant, gross)
    remaining = gross
    seen_coupon_ids = []
    relevant.each do |line|
      coupon = resolve(line)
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

  # 明細のクーポンを確定する。確定済みスナップショット（注文編集で
  # 引き継いだもの）は期間を再確認せず、対象・利用済みだけ確認する。
  # 戻り値は Coupon（本体が削除済みのスナップショットは nil）、
  # エラー時は :error
  def resolve(line)
    return resolve_snapshot(line) if line.coupon_code.present? && !newly_resolved?(line)

    coupon = applicable_coupon(line)
    return :error unless coupon
    return :error unless check_eligible_and_unused(line, coupon)

    line.coupon_id = coupon.id
    line.coupon_code = coupon.code
    line.coupon_discount_type = coupon.discount_type
    line.coupon_discount_value = coupon.discount_value
    line.instance_variable_set(:@coupon_newly_resolved, true)
    coupon
  end

  def resolve_snapshot(line)
    coupon = line.coupon_id.present? ? Coupon.find_by(id: line.coupon_id) : nil
    return nil if coupon.nil?
    return :error unless check_eligible_and_unused(line, coupon)

    coupon
  end

  def newly_resolved?(line)
    line.instance_variable_get(:@coupon_newly_resolved) == true
  end

  # 登録時点で有効な紐付けクーポン。期間重複が禁止されているため最大1件
  def applicable_coupon(line)
    coupon = line.product.product_coupons.includes(:coupon).map(&:coupon)
                 .select { |candidate| candidate.active_on?(@today) }
                 .min_by { |candidate| [ candidate.starts_on, candidate.id ] }
    return coupon if coupon

    add_error("商品「#{line.product.label}」に適用できるクーポンがありません" \
              "（有効期間内のクーポンが紐付いていません）")
    nil
  end

  def check_eligible_and_unused(line, coupon)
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
