# frozen_string_literal: true

# 仕入先マスター。入庫予定と発注が仕入先コード（CD）で参照し、
# 商品戸籍の既定仕入先からも参照される。
# 締め日（closing_day）は請求管理（仕入先への支払い）の締めに使う。
# 1〜31で、31は末日として扱い、短い月は月末に寄せる。
class Supplier < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
  include AuditLoggable

  # 締め日の範囲と既定値（末日）の正。支払い通知側の検証もここを参照する
  CLOSING_DAYS = (1..31).freeze
  DEFAULT_CLOSING_DAY = CLOSING_DAYS.end

  # 住所は監査ログへ複製しない（支払い先アドレスは
  # SupplierPaymentDestination 側で変更を監査ログに残す）
  audit_excluded_attributes %i[address]

  has_many :inbound_schedules, dependent: :restrict_with_error
  has_many :purchase_orders, dependent: :restrict_with_error
  has_many :supplier_payment_notices, dependent: :restrict_with_error,
           inverse_of: :supplier
  has_many :payment_destinations, class_name: "SupplierPaymentDestination",
           dependent: :destroy, inverse_of: :supplier
  accepts_nested_attributes_for :payment_destinations, allow_destroy: true,
                                reject_if: :all_blank
  has_many :default_product_registries, class_name: "ProductRegistry",
           foreign_key: :default_supplier_id, dependent: :restrict_with_error,
           inverse_of: :default_supplier

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
  validates :closing_day, inclusion: { in: CLOSING_DAYS }

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_not_referenced, prepend: true

  def label
    "#{code} #{name}"
  end

  # 締め日の表示（31は末日）
  def self.closing_day_label(day)
    return "末日" if day == DEFAULT_CLOSING_DAY

    "#{day}日"
  end

  def closing_day_label
    self.class.closing_day_label(closing_day)
  end

  # 締め日の選択肢（画面フォーム用。値は文字列で渡す）
  def self.closing_day_options
    CLOSING_DAYS.map { |day| { value: day.to_s, label: closing_day_label(day) } }
  end

  # 指定した年月の締め日（短い月は月末に寄せる）
  def closing_date_on(year, month)
    last_day = Date.new(year, month, -1).day
    Date.new(year, month, [ closing_day, last_day ].min)
  end

  # 締め日が指定した年月に属する請求期間 [開始日, 締め日]。
  # 前月の締め日の翌日から今月の締め日までで、期間同士は
  # 隙間なく・重なりなく続く（締め日20日なら前月21日〜今月20日）
  def closing_period(year, month)
    period_to = closing_date_on(year, month)
    previous_month = Date.new(year, month, 1).prev_month
    previous_closing = closing_date_on(previous_month.year, previous_month.month)
    [ previous_closing + 1, period_to ]
  end

  scope :ordered, -> { order(:code) }

  # 一覧共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[code name].freeze

  # 仕入先マスター一覧の検索（部分一致、いずれも任意）
  def self.search(code: nil, name: nil)
    scope = ordered
    scope = scope.where("code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  private

  def ensure_not_referenced
    errors.add(:base, "入庫予定が存在する仕入先は削除できません") if inbound_schedules.exists?
    errors.add(:base, "発注が存在する仕入先は削除できません") if purchase_orders.exists?
    if supplier_payment_notices.exists?
      errors.add(:base, "支払い通知が存在する仕入先は削除できません")
    end
    if default_product_registries.exists?
      errors.add(:base, "既定仕入先として設定されている仕入先は削除できません")
    end
    throw(:abort) if errors[:base].any?
  end
end
