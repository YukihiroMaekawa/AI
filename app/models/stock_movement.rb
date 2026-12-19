# frozen_string_literal: true

# 在庫移動台帳の1行。在庫数量が変わるたびに、SKU・棚・ロット・増減・
# 理由（種別）・日時を記録する。記録は在庫変更と同一トランザクションで
# Inventory::StockMovementRecorder が行い、片方だけが残らないようにする。
# SKU・商品表示名・棚ラベル・ロット番号は記録時点のスナップショットで、
# 在庫行やマスターが削除されても台帳として読めるようにする。
# 過去の移動は記録が無いため、台帳導入以降の移動だけが並ぶ。
class StockMovement < ApplicationRecord
  include AuditLoggable
  include HasLabels

  has_label :kind

  KINDS = {
    "inbound" => "入庫",
    "inbound_cancellation" => "入庫取消",
    "shipment" => "出庫",
    "return_restock" => "返品戻し",
    "disposal" => "廃棄",
    "transfer_out" => "棚移動（出）",
    "transfer_in" => "棚移動（入）",
    "registration" => "在庫登録",
    "adjustment" => "在庫調整",
    "stocktaking" => "棚卸し"
  }.freeze

  belongs_to :product_variant, optional: true
  belongs_to :shelf, optional: true

  enum :kind, KINDS.keys.index_by(&:itself), validate: true

  validates :sku, :product_label, :shelf_label, presence: true
  validates :quantity_delta, presence: true,
                             numericality: { only_integer: true, other_than: 0 }
  validates :quantity_after, presence: true,
                             numericality: { only_integer: true,
                                             greater_than_or_equal_to: 0 }

  scope :recent_first, -> { order(created_at: :desc, id: :desc) }

  FILTER_KEYS = %i[code kind date_from date_to].freeze

  # 台帳一覧の検索（SKU・商品名の部分一致、種別、日付範囲。いずれも任意）
  def self.filtered(code: nil, kind: nil, date_from: nil, date_to: nil)
    scope = recent_first
    scope = scope.where("sku ILIKE :q OR product_label ILIKE :q", q: "%#{code}%") if code.present?
    scope = scope.where(kind: kind) if kind.present? && KINDS.key?(kind)
    from = parse_date(date_from)
    to = parse_date(date_to)
    scope = scope.where(created_at: from.beginning_of_day..) if from
    scope = scope.where(created_at: ..to.end_of_day) if to
    scope
  end

  def self.parse_date(value)
    return nil if value.blank?

    Date.parse(value.to_s)
  rescue Date::Error
    nil
  end

  def self.kind_options
    KINDS.map { |value, label| { value: value, label: label } }
  end

  # 増減の表示（正の値は + を付ける。判定ではなく表示整形なのでサーバーで作る）
  def quantity_delta_label
    return "+#{quantity_delta}" if quantity_delta.positive?

    quantity_delta.to_s
  end
end
