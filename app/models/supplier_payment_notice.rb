# frozen_string_literal: true

# 支払い通知（請求管理。仕入先への支払い側）。
# 仕入先ごとの締め期間の仕入れ（完了した発注）を集計して発行し、
# 明細（SupplierPaymentNoticeLine）と金額は発行時点のスナップショット
# として保持する。発行後に仕入れが変わっても金額は変わらない。
# 状態は発行済み→取消済み。同じ仕入先・同じ締め日の発行済みは1件だけで、
# 取消後は再発行できる（発行は Billing::PaymentNoticeIssuer が担う）。
class SupplierPaymentNotice < ApplicationRecord
  include AuditLoggable
  include HasLabels

  has_label :status

  STATUSES = {
    "issued" => "発行済み",
    "cancelled" => "取消済み"
  }.freeze

  belongs_to :supplier, optional: true
  has_many :supplier_payment_notice_lines,
           -> { order(:order_date, :order_number, :id) },
           dependent: :destroy, inverse_of: :supplier_payment_notice

  enum :status, STATUSES.keys.index_by(&:itself), validate: true

  validates :number, presence: true, uniqueness: true
  validates :supplier_code, :supplier_name, presence: true
  validates :closing_day, inclusion: { in: 1..31 }
  validates :period_from, :period_to, :issued_at, presence: true
  validates :amount_excluding_tax, :tax_amount, :amount_including_tax,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :amounts_consistent
  validate :period_order

  before_validation :assign_number, on: :create

  # 取消できるか（発行済みだけ）。画面のボタン表示もこの判定を使う
  def cancellable?
    issued?
  end

  # 締め日の表示（31は末日）
  def closing_day_label
    Supplier.closing_day_label(closing_day)
  end

  # 請求期間の表示（例: 2026/11/21〜2026/12/20）
  def period_label
    "#{period_from.strftime('%Y/%m/%d')}〜#{period_to.strftime('%Y/%m/%d')}"
  end

  # 対象の締め月の表示（締め日が属する月。例: 2026年12月締め）
  def closing_month_label
    period_to.strftime("%Y年%-m月締め")
  end

  def self.status_options
    STATUSES.map { |value, label| { value: value, label: label } }
  end

  # 一覧共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[closing_month supplier_id status].freeze

  # 支払い通知一覧の絞り込み（いずれも任意）。締め日の新しい順。
  # closing_month は "2026-12" 形式で、締め日がその月に属するものを出す
  def self.filtered(closing_month: nil, supplier_id: nil, status: nil)
    scope = includes(:supplier_payment_notice_lines)
            .order(period_to: :desc, id: :desc)
    month = parse_closing_month(closing_month)
    scope = scope.where(period_to: month..month.end_of_month) if month
    scope = scope.where(supplier_id: supplier_id) if supplier_id.present?
    scope = scope.where(status: status) if status.present? && STATUSES.key?(status)
    scope
  end

  # "2026-12" 形式（画面の月入力）を月初日に寄せる。不正な値は nil
  def self.parse_closing_month(value)
    return nil if value.blank?

    Date.strptime("#{value}-01", "%Y-%m-%d")
  rescue Date::Error
    nil
  end

  private

  # 支払い通知番号の自動採番: PAY-<締め月YYYYMM>-<連番6桁>。
  # 連番は supplier_payment_notices.id のシーケンスから nextval で取る
  # （発注番号と同じ方式）
  def assign_number
    return if number.present?
    return if period_to.blank?

    sequence = self.class.connection.select_value(
      "SELECT nextval(pg_get_serial_sequence('supplier_payment_notices', 'id'))"
    ).to_i
    self.number = "PAY-#{period_to.strftime('%Y%m')}-#{format('%06d', sequence % 1_000_000)}"
  end

  # 税込 = 税抜 + 税額（お金の整合性。DBのチェック制約と同じ規則）
  def amounts_consistent
    return if [ amount_excluding_tax, tax_amount, amount_including_tax ].any?(&:nil?)
    return if amount_including_tax == amount_excluding_tax + tax_amount

    errors.add(:amount_including_tax, "は税抜金額と税額の合計でなければなりません")
  end

  def period_order
    return if period_from.blank? || period_to.blank?
    return if period_from <= period_to

    errors.add(:period_to, "は請求期間の開始日以降でなければなりません")
  end
end
