# frozen_string_literal: true

# 注文明細（注文ヘッダーに対する販売用商品CD×個数の行）。
# 単価（税抜）と税率は注文時点の商品特性の販売金額をスナップショットする。
# 価格改定で過去注文の金額が変わらないようにするためで、販売金額が
# 未設定の場合は単価・税率とも未設定（nil）のままになる。
class OrderLine < ApplicationRecord
  include AuditLoggable
  belongs_to :order
  belongs_to :product_variant
  # 確定したクーポン（本体が削除されても番号等のスナップショットは残る）
  belongs_to :coupon, optional: true
  has_many :allocations, dependent: :destroy
  has_many :ticket_issuances, dependent: :destroy
  # 売上データ（明細を作り直しても計上済み売上はスナップショットで残す）
  has_many :sales_records, dependent: :nullify

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :product_variant_id, uniqueness: { scope: :order_id }
  validates :unit_price, numericality: { only_integer: true,
                                         greater_than_or_equal_to: 0 },
            allow_nil: true
  validates :tax_rate, inclusion: { in: ->(_) { TaxCalculator::RATES } },
            allow_nil: true
  validates :coupon_discount_amount,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  before_validation :snapshot_price, on: :create
  validate :variant_orderable, on: :create

  # 価格が確定しているか（販売金額が未設定のまま注文された明細は未確定）
  def priced?
    unit_price.present?
  end

  # 明細金額（税抜、円）。価格未確定なら nil
  def amount
    return nil unless priced?

    quantity.to_i * unit_price
  end

  private

  # 販売期間外の企画の商品は注文登録できない（企画未設定は常時可）
  def variant_orderable
    return if product_variant.nil? || product_variant.orderable_on?
    return if order.ticket_application&.status == "won" &&
              order.ticket_application.winning_choice&.product_variant_id == product_variant_id

    errors.add(:product_variant, "は販売期間外の商品企画のため注文登録できません")
  end

  # 商品特性の現在の販売金額を写す。単価が明示されている場合（注文編集で
  # 既存明細のスナップショットを引き継ぐ場合）は上書きしない
  def snapshot_price
    return if unit_price.present? || product_variant.nil? || product_variant.price.nil?

    self.unit_price = product_variant.price
    self.tax_rate = product_variant.tax_rate
  end
end
