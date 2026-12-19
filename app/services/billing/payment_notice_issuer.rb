# frozen_string_literal: true

# 支払い通知の発行（請求管理。仕入先への支払い側）。
# 仕入先ごとの締め日で区切った請求期間の仕入れ（完了した発注。
# 入庫予定は金額を持たないため対象外）を集計し、明細と金額を
# 発行時点のスナップショットとして保持する。
#
# - 対象月は「締め日が属する月」。期間は仕入先の締め日で決まる
#   （締め日20日・対象月2026年12月なら 2026/11/21〜2026/12/20）
# - 仕入先を指定した場合はその仕入先だけ、指定しない場合は全仕入先が対象
# - 締め日がまだ来ていない・対象期間に完了した発注が無い・同じ締め日の
#   発行済み通知がある仕入先は見送る（取消済みだけなら再発行できる）
# - 税額は発注ごとに税率別で端数処理済みの合計を積み上げる
#   （明細全体で再計算すると発注側の金額とずれるため）
# - スナップショットの組み立ては PaymentNoticeSnapshotBuilder へ委譲する
class Billing::PaymentNoticeIssuer
  # 発行結果。issued は今回発行した通知、skipped_count は見送った仕入先数
  Result = Struct.new(:issued, :skipped_count, keyword_init: true)

  def self.call(target_month:, supplier: nil, today: Time.zone.today)
    new(target_month: target_month, supplier: supplier, today: today).call
  end

  def initialize(target_month:, supplier:, today:)
    @target_month = target_month
    @supplier = supplier
    @today = today
  end

  def call
    month = normalize_month!
    issued = []
    skipped_count = 0
    target_suppliers.each do |target|
      notice = issue_for(month, target)
      next issued << notice if notice

      skipped_count += 1
    end
    Result.new(issued: issued, skipped_count: skipped_count)
  end

  private

  # 対象月を月初日に寄せる（"2026-12" 形式と Date の両方を受ける）
  def normalize_month!
    month = @target_month.is_a?(Date) ? @target_month.beginning_of_month
                                      : SupplierPaymentNotice.parse_closing_month(@target_month)
    return month if month

    raise Billing::InvalidOperation, "対象月を指定してください"
  end

  def target_suppliers
    return [ @supplier ] if @supplier

    Supplier.ordered.to_a
  end

  # 仕入先1件分の発行。見送る場合は nil。
  # 仕入先を指定した発行で締め日がまだ来ていない場合は理由を返す
  def issue_for(month, supplier)
    period_from, period_to = supplier.closing_period(month.year, month.month)
    return not_yet_closed! if period_to > @today

    orders = completed_orders(supplier, period_from, period_to)
    return nil if orders.empty?
    return nil if issued_exists?(supplier, period_to)

    create_notice(supplier, period_from, period_to, orders)
  rescue ActiveRecord::RecordNotUnique
    # 同時発行で部分ユニークインデックスに当たった場合は発行済みとして見送る
    nil
  end

  def not_yet_closed!
    return nil unless @supplier

    raise Billing::InvalidOperation, "締め日がまだ来ていないため発行できません"
  end

  def completed_orders(supplier, period_from, period_to)
    PurchaseOrder.where(supplier: supplier, status: :completed,
                        order_date: period_from..period_to)
                 .includes(:warehouse,
                           purchase_order_lines: { product_variant: :product })
                 .order(:order_date, :order_number).to_a
  end

  def issued_exists?(supplier, period_to)
    SupplierPaymentNotice.exists?(supplier: supplier, period_to: period_to,
                                  status: :issued)
  end

  def create_notice(supplier, period_from, period_to, orders)
    snapshot = Billing::PaymentNoticeSnapshotBuilder.build(
      supplier: supplier, period_from: period_from, period_to: period_to,
      orders: orders, issued_at: Time.current
    )
    SupplierPaymentNotice.transaction do
      notice = SupplierPaymentNotice.create!(snapshot.notice_attributes)
      snapshot.line_attributes.each do |attributes|
        notice.supplier_payment_notice_lines.create!(attributes)
      end
      notice
    end
  end
end
