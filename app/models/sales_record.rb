# frozen_string_literal: true

# 売上データ。注文の出荷完了時に注文明細単位で計上し（kind=sale）、
# 返品時はマイナス計上する（kind=return。数量・金額は負数）。
# 集計は売上と返品を合計した純額で見る。
#
# 計上は Sales::SalesRecorder が一手に担い、画面・APIからは作成・編集できない。
# 注文番号・商品コード・商品名・販売用商品CD・SKU・色・サイズは計上時点のスナップショットで、
# 注文・明細・商品特性が後から編集・削除されても集計は変わらない
# （ポイント台帳が注文番号を持つ方式と揃える）。
# 顧客名は個人情報のため持たず、顧客は ID で参照する。
class SalesRecord < ApplicationRecord
  include AuditLoggable
  include HasLabels

  has_label :kind

  KINDS = {
    "sale" => "売上",
    "return" => "返品"
  }.freeze

  enum :kind, { sale: "sale", return: "return" }, validate: true

  belongs_to :customer
  belongs_to :order, optional: true
  belongs_to :order_line, optional: true
  belongs_to :product_variant, optional: true
  belongs_to :shipment_return, optional: true

  validates :sale_date, presence: true
  validates :order_number, :product_code, :product_name, :sales_code, :sku, presence: true
  validates :quantity, numericality: { only_integer: true, other_than: 0 }
  validates :unit_price, numericality: { only_integer: true,
                                         greater_than_or_equal_to: 0 }
  validates :tax_rate, inclusion: { in: ->(_) { TaxCalculator::RATES } }
  validates :amount_excluding_tax, :tax_amount, :amount_including_tax,
            numericality: { only_integer: true }
  validate :quantity_sign_matches_kind
  validate :amounts_consistent

  scope :in_period, ->(from, to) { where(sale_date: from..to) }

  private

  # 売上は正数・返品は負数（DBのチェック制約と同じ規則をモデルでも担保する）
  def quantity_sign_matches_kind
    return if quantity.nil?

    if sale? && !quantity.positive?
      errors.add(:quantity, "は売上の場合は正の数でなければなりません")
    elsif return? && !quantity.negative?
      errors.add(:quantity, "は返品の場合は負の数でなければなりません")
    end
  end

  # 税込 = 税抜 + 税額（お金の整合性。DBのチェック制約と同じ規則）
  def amounts_consistent
    return if [ amount_excluding_tax, tax_amount, amount_including_tax ].any?(&:nil?)
    return if amount_including_tax == amount_excluding_tax + tax_amount

    errors.add(:amount_including_tax, "は税抜金額と税額の合計でなければなりません")
  end
end
