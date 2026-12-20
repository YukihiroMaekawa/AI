# frozen_string_literal: true

# 箱割りの結果できる「箱」= 伝票1枚に対応する配送単位。
# 1注文が配送種別（通常／メール便／クール便）と容積率の都合で複数箱に分かれる。
# 同一出荷先のまとめ出荷では、1つの箱に複数注文の商品が入る。
# order は代表注文（同梱注文のうち最も小さい注文ID）で、伝票番号の採番と
# 宛名・配送業者などの表示に使う。同梱注文の正は箱明細→引当→注文明細で辿る
# （member_orders）ため、箱と注文の対応を別テーブルに二重に持たない（SSoT）。
class ShipmentBox < ApplicationRecord
  include AuditLoggable
  include HasLabels

  has_label :delivery_type
  has_label :status

  # 代表注文（まとめ出荷でない箱では、その箱の唯一の注文）
  belongs_to :order
  belongs_to :packing_run
  has_many :items, class_name: "ShipmentBoxItem", dependent: :destroy, inverse_of: :shipment_box
  has_many :inserts, class_name: "ShipmentBoxInsert", dependent: :destroy,
                     inverse_of: :shipment_box
  has_many :allocations, through: :items
  has_many :order_lines, through: :allocations
  has_many :orders, -> { distinct.reorder("orders.id") }, through: :order_lines
  # 返品の記録（1箱につき1件まで。登録・取消で箱と注文のステータスが連動する）
  has_one :shipment_return, dependent: :destroy
  # 配車確定後のトラックと訪問順（箱の状態・配送先は既存の正を参照）
  belongs_to :truck, optional: true

  DELIVERY_TYPES = {
    "normal" => "通常",
    "mail" => "メール便",
    "cool" => "クール便"
  }.freeze

  STATUSES = {
    "packed" => "箱割り済",
    "shipped" => "出庫済",
    "returned" => "返品済"
  }.freeze

  # 出庫を経た箱（返品済みは出庫済みを経ている）。箱割り取消の可否や
  # 出荷済み一覧など「出庫済み箱」の定義はここ1か所が正
  SHIPPED_OR_RETURNED_STATUSES = %w[shipped returned].freeze

  enum :status, { packed: "packed", shipped: "shipped", returned: "returned" },
       validate: true

  validates :sequence, presence: true
  validates :delivery_type, presence: true, inclusion: { in: DELIVERY_TYPES.keys }
  validates :slip_number, presence: true, uniqueness: true
  validates :status, presence: true
  validates :visit_order, numericality: { only_integer: true, greater_than: 0 },
                          if: -> { truck_id.present? }
  validates :visit_order, absence: true, if: -> { truck_id.blank? }

  scope :shipped_or_returned, -> { where(status: SHIPPED_OR_RETURNED_STATUSES) }

  # この箱に商品が入っている注文の一覧（注文ID順）。
  # 明細が無い箱（手作業で作られた箱など）は代表注文だけを返す。
  # items とその先（引当→注文明細→注文）が読み込み済みならクエリを発行しない。
  def member_orders
    found =
      if items.loaded?
        items.filter_map { |item| item.allocation&.order_line&.order }
             .uniq.sort_by(&:id)
      else
        orders.to_a
      end
    found.presence || [ order ]
  end

  # 同梱注文の注文番号（表示・API・Webhook 用）
  def order_numbers
    member_orders.map(&:order_number)
  end

  # 複数注文のまとめ出荷の箱か
  def consolidated?
    member_orders.size > 1
  end

  # 箱の中身に含まれる取扱フラグの表示名（例: ["危険物"]、["割れ物"]）。
  # 伝票PDF・画面のバッジ表示用。表示名の正は ProductRegistry::HANDLING_LABELS
  def handling_labels
    variants = items.map { |item| item.allocation.stock.product_variant }
    ProductRegistry::HANDLING_LABELS.filter_map do |flag, label|
      label if variants.any? { |variant| variant.product_registry.public_send(flag) }
    end
  end

  # 画面バッジ用（ラベルと色の組）
  def handling_badges
    variants = items.map { |item| item.allocation.stock.product_variant }
    ProductRegistry::HANDLING_LABELS.filter_map do |flag, label|
      if variants.any? { |variant| variant.product_registry.public_send(flag) }
        { label: label, color: ProductRegistry::HANDLING_COLORS[flag] }
      end
    end
  end

  # 出庫を経た箱か（返品済み含む。定義は SHIPPED_OR_RETURNED_STATUSES）
  def shipped_or_returned?
    SHIPPED_OR_RETURNED_STATUSES.include?(status)
  end

  # 箱に入っている明細の合計個数
  def total_quantity
    items.sum(&:quantity) + inserts.sum(&:quantity)
  end

  # 箱割りでは梱包サイズ区分ごとに箱を分ける（サイズの正は箱内商品戸籍）
  def packaging_size
    sizes = items.map do |item|
      item.allocation.stock.product_variant.product_registry.packaging_size
    end.uniq
    return unless sizes.one? && ProductRegistry::PACKAGING_SIZES.include?(sizes.first)

    sizes.first
  end

  # 検品済みの引当の件数
  def inspected_allocations_count
    allocations.count(&:inspected?)
  end

  # 出庫可能か（箱割り済で、引当があり、その全てが検品済みのときだけ true。
  # 出庫済・返品済の箱は検品済みでも出庫対象にしない）
  def ready_to_ship?
    packed? && allocations.size.positive? &&
      inspected_allocations_count == allocations.size
  end

  scope :ordered, -> { order(:sequence) }
end
