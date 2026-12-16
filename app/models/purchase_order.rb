# frozen_string_literal: true

# 発注（ヘッダー）。仕入先・納品先倉庫・発注日・納品希望日と、明細
# （商品×数量×税抜単価×税率）を持つ。入庫予定とは別管理で、自動生成や
# 紐付けはしない。ステータスは下書き→発注済→完了／キャンセル。
# 編集・削除は下書きのみ、発注済後は完了かキャンセルだけができる。
#
# 金額計算のルールは TaxCalculator が正（注文と共用）。
# 明細金額（税抜）= 数量 × 税抜単価、合計 = 税抜小計 + 税額合計。
class PurchaseOrder < ApplicationRecord
  include LabeledOptions
  include HasLines
  include AuditLoggable
  include HasLabels

  has_label :status

  # HasLines の差分宣言（明細の関連名と、変更を禁止するステータス・文言）
  self.lines_association = :purchase_order_lines
  self.locked_statuses = %w[ordered completed cancelled]
  self.locked_message = "下書き以外の発注は変更できません"

  belongs_to :supplier
  belongs_to :warehouse
  has_many :purchase_order_lines, -> { order(:id) }, dependent: :destroy,
           inverse_of: :purchase_order

  STATUSES = {
    "draft" => "下書き",
    "ordered" => "発注済",
    "completed" => "完了",
    "cancelled" => "キャンセル"
  }.freeze

  # 選択できる消費税率（%）。正は TaxCalculator::RATES
  TAX_RATES = TaxCalculator::RATES

  enum :status, { draft: "draft", ordered: "ordered",
                  completed: "completed", cancelled: "cancelled" }, validate: true

  validates :order_number, presence: true, uniqueness: true
  validates :order_date, presence: true
  validates :desired_delivery_date, presence: true

  before_validation :assign_order_number, on: :create
  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_draft, prepend: true

  def self.status_options
    hash_options(STATUSES)
  end

  def self.tax_rate_options
    TaxCalculator.rate_options
  end

  # 画面フォームの明細パラメータの正規化。空行（商品未選択）を除外し、
  # 同じ商品・単価・税率の行は数量を合算する（単価や税率が違う行は分けたまま）。
  # 注文・入庫予定の NormalizesLines は商品だけで合算するため、発注では使わない
  def self.normalize_lines(raw_lines)
    merged = {}
    raw_lines.each do |line|
      product_variant_id = line[:product_variant_id].to_i
      next if product_variant_id <= 0

      key = [ product_variant_id, line[:unit_price].to_i, line[:tax_rate].to_i ]
      merged[key] = (merged[key] || 0) + line[:quantity].to_i
    end
    merged.map do |(product_variant_id, unit_price, tax_rate), quantity|
      { product_variant_id: product_variant_id, quantity: quantity, unit_price: unit_price, tax_rate: tax_rate }
    end
  end

  # 編集・削除ができるか（下書きだけ）。画面のボタン表示もこの判定を使う
  def editable?
    draft?
  end

  def deletable?
    draft?
  end

  # 状態遷移の可否（画面のボタン表示と遷移メソッドのガードで共用する）
  def placeable?
    draft?
  end

  def completable?
    ordered?
  end

  def cancellable?
    draft? || ordered?
  end

  # 下書き→発注済
  def place_order!
    transition_to!(:ordered, placeable?, "下書きの発注だけを発注済にできます")
  end

  # 発注済→完了
  def complete!
    transition_to!(:completed, completable?, "発注済の発注だけを完了にできます")
  end

  # 下書き／発注済→キャンセル
  def cancel!
    transition_to!(:cancelled, cancellable?, "完了・キャンセル済みの発注はキャンセルできません")
  end

  # 税抜小計（明細金額の合計、円）
  def subtotal
    purchase_order_lines.sum(&:amount)
  end

  # 税率ごとの内訳（税率の高い順）。
  # [{ tax_rate:, taxable_amount:, tax_amount: }, ...] で、明細のある税率だけ返す
  def tax_breakdown
    TaxCalculator.breakdown(purchase_order_lines)
  end

  # 税額合計（円）
  def tax_total
    TaxCalculator.tax_total(purchase_order_lines)
  end

  # 合計金額（税込、円）
  def total_amount
    subtotal + tax_total
  end

  # 一覧共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[order_number supplier_id warehouse_id status ordered_from ordered_to].freeze

  # 発注一覧の絞り込み（いずれも任意、部分一致は ILIKE）
  def self.filtered(order_number: nil, supplier_id: nil, warehouse_id: nil,
                    status: nil, ordered_from: nil, ordered_to: nil)
    scope = includes(:supplier, :warehouse, purchase_order_lines: { product_variant: :product })
    scope = scope.where("purchase_orders.order_number ILIKE ?", "%#{order_number}%") if order_number.present?
    scope = scope.where(supplier_id: supplier_id) if supplier_id.present?
    scope = scope.where(warehouse_id: warehouse_id) if warehouse_id.present?
    scope = scope.where(status: status) if status.present?
    scope = scope.where(order_date: ordered_from..) if ordered_from.present?
    scope = scope.where(order_date: ..ordered_to) if ordered_to.present?
    scope
  end

  private

  # 発注番号の自動採番: PO-<発注日YYYYMMDD>-<連番6桁>。
  # 連番は purchase_orders.id のシーケンスから nextval で取る。
  # maximum(:id)+1 は同時登録で同じ番号になり一意制約違反（500）に
  # なるため使わない。nextval はアトミックでロールバックでも戻らず
  # 重複しない（その分 id に欠番が出るが、どちらも欠番は問題ない）
  def assign_order_number
    return if order_number.present?

    date = (order_date || Time.zone.today).strftime("%Y%m%d")
    sequence = self.class.connection.select_value(
      "SELECT nextval(pg_get_serial_sequence('purchase_orders', 'id'))"
    ).to_i
    self.order_number = "PO-#{date}-#{format('%06d', sequence % 1_000_000)}"
  end

  def transition_to!(new_status, allowed, message)
    unless allowed
      errors.add(:base, message)
      raise ActiveRecord::RecordInvalid, self
    end
    update!(status: new_status)
  end

  def ensure_draft
    return if draft?

    errors.add(:base, "下書き以外の発注は削除できません")
    throw(:abort)
  end
end
