# frozen_string_literal: true

# クーポン。番号（code）で発行し、定額（円）または定率（%）の割引と
# 有効期間（終了日が無ければ無期限）を持つ。使える顧客は
# 全顧客対象（all_customers）か、対象顧客（CouponCustomer）の選択で決める。
# クーポン対象の販売用商品CDへの紐付けは ProductVariantCoupon が持ち、
# 同じ販売用商品CDに期間が重なるクーポンは紐付けられない。
# 注文登録時に確定した内容は注文明細へスナップショットされるため、
# ここを編集しても確定済み注文の金額は変わらない。
class Coupon < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
  include AuditLoggable
  include HasLabels

  has_label :discount_type

  DISCOUNT_TYPES = {
    "fixed" => "定額",
    "percentage" => "定率"
  }.freeze

  has_many :coupon_customers, dependent: :destroy, inverse_of: :coupon
  has_many :customers, through: :coupon_customers
  has_many :product_variant_coupons, dependent: :destroy, inverse_of: :coupon
  has_many :product_variants, through: :product_variant_coupons
  # 確定済み注文明細（利用履歴）。ある間は削除できない
  has_many :order_lines, dependent: :restrict_with_error, inverse_of: :coupon

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
  validates :discount_type, presence: true, inclusion: { in: DISCOUNT_TYPES.keys }
  validates :discount_value, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :discount_value,
            numericality: { less_than_or_equal_to: 100 },
            if: -> { discount_type == "percentage" }
  validates :starts_on, presence: true
  validate :ends_on_not_before_starts_on
  validate :period_does_not_overlap_linked_variants, on: :update

  before_destroy :ensure_not_used, prepend: true

  scope :ordered, -> { order(:code) }

  # 一覧共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[code name].freeze

  def self.search(code: nil, name: nil)
    scope = ordered
    scope = scope.where("code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  def self.discount_type_options
    hash_options(DISCOUNT_TYPES)
  end

  # 指定日に有効か（開始日〜終了日、終了日が無ければ無期限）
  def active_on?(date)
    starts_on <= date && (ends_on.nil? || date <= ends_on)
  end

  # 期間が重なるか（無期限は終わりが無いものとして扱う）
  def period_overlaps?(other)
    starts_on <= (other.ends_on || Date::Infinity.new) &&
      other.starts_on <= (ends_on || Date::Infinity.new)
  end

  # この顧客が使えるか（全顧客対象、または対象顧客に選択されている）
  def eligible_customer?(customer)
    return false if customer.nil?
    return true if all_customers?

    coupon_customers.exists?(customer_id: customer.id)
  end

  # この顧客が既に使ったか（1顧客あたり1回まで）。
  # キャンセル済み注文の分は利用に数えない（キャンセルで使える状態に戻る）。
  # excluding_order_id は注文編集時に自分自身を除くため
  def used_by?(customer, excluding_order_id: nil)
    return false if customer.nil?

    scope = order_lines.joins(:order)
                       .where(orders: { customer_id: customer.id })
                       .where.not(orders: { status: "cancelled" })
    scope = scope.where.not(orders: { id: excluding_order_id }) if excluding_order_id
    scope.exists?
  end

  # 利用件数（キャンセル済み注文の分は除く）
  def usage_count
    order_lines.joins(:order).where.not(orders: { status: "cancelled" }).count
  end

  # 割引の表示名（例: 500円引き / 10%引き）
  def discount_label
    discount_type == "percentage" ? "#{discount_value}%引き" : "#{discount_value}円引き"
  end

  # 期間の表示名（例: 2026-12-01 〜 無期限）
  def period_label
    "#{starts_on.iso8601} 〜 #{ends_on ? ends_on.iso8601 : '無期限'}"
  end

  # 状態の表示名（開始前 / 利用可能 / 終了）。判定はサーバー側で今日と比較する
  def status_label(today = Time.zone.today)
    return "開始前" if today < starts_on
    return "終了" if ends_on && today > ends_on

    "利用可能"
  end

  def label
    "#{code} #{name}"
  end

  # 本体と対象顧客・販売用商品CD紐付けを1トランザクションで保存する。
  # クーポン行を先にロック（更新）してから紐付けを変えることで、
  # 注文登録側のロック確認と競合しない。検証エラーは自身に集める。
  def save_with_links(customer_ids:, product_variant_ids:)
    if !all_customers? && customer_ids.empty?
      errors.add(:base, "対象顧客を選択するか、全顧客対象にしてください")
      return false
    end

    transaction do
      save!
      lock!
      replace_links(coupon_customers, :customer_id, all_customers? ? [] : customer_ids)
      replace_links(product_variant_coupons, :product_variant_id, product_variant_ids)
    end
    true
  rescue ActiveRecord::RecordInvalid => e
    copy_errors(e.record)
    false
  end

  private

  # 紐付け（対象顧客／販売用商品CD）を指定IDの集合へ差し替える
  def replace_links(links, foreign_key, ids)
    links.where.not(foreign_key => ids).destroy_all
    (ids - links.pluck(foreign_key)).each do |id|
      links.create!(foreign_key => id)
    end
  end

  def copy_errors(record)
    return if record.equal?(self)

    record.errors.each do |error|
      errors.add(:base, error.full_message)
    end
  end

  def ends_on_not_before_starts_on
    return if starts_on.nil? || ends_on.nil? || ends_on >= starts_on

    errors.add(:ends_on, "は開始日以降の日付にしてください")
  end

  # 期間を変更すると、紐付いた販売用商品CDで他のクーポンと期間が重なる場合がある
  def period_does_not_overlap_linked_variants
    return unless starts_on_changed? || ends_on_changed?

    product_variant_coupons.includes(product_variant: { product_variant_coupons: :coupon }).each do |link|
      others = link.product_variant.product_variant_coupons.reject { |other| other.coupon_id == id }
      next unless others.any? { |other| period_overlaps?(other.coupon) }

      errors.add(:base, "販売用商品CD「#{link.product_variant.label}」で他のクーポンと期間が重なります")
      break
    end
  end

  def ensure_not_used
    return unless order_lines.exists?

    errors.add(:base, "注文で利用済みのクーポンは削除できません")
    throw(:abort)
  end
end
