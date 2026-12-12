# frozen_string_literal: true

class Stock < ApplicationRecord
  include WebhookNotifiable
  include AuditLoggable

  belongs_to :product
  belongs_to :shelf
  has_many :allocations, dependent: :restrict_with_error
  has_many :stock_disposals, dependent: :restrict_with_error

  # 廃棄（StockDisposer）と返品の在庫戻し（ReturnRestocker）だけが立てるフラグ。
  # 通常は在庫数が引当済み数を下回らないよう検証するが、引当済み分の廃棄では
  # 在庫数だけを減らし、廃棄後のロットへの在庫戻しでも下回ったままのことが
  # あるため、その経路に限って検証を外す（出庫時に在庫不足エラーとして表面化する）
  attr_accessor :allow_quantity_below_allocated

  # 引当可能数（在庫数 − 引当済み数。引当済み数はカラムで管理する）
  def available_quantity
    quantity - allocated_quantity
  end

  # 引当可能数（マイナスは0に丸める）。引当プランの合計と一覧用集計で共有するルール。
  # 期限切れ数（ExpiredStockRefresher が管理）は引当対象外として差し引く
  def allocatable_quantity
    [ available_quantity - expired_quantity, 0 ].max
  end

  # 賞味期限を過ぎているロットかどうか（期限なしは対象外）
  def expired?(today: Date.current)
    expiry_date.present? && expiry_date < today
  end

  # 期限切れのロット（#expired? のクエリ版。期限切れ数再計算の対象）
  def self.expired(today = Date.current)
    where("expiry_date < ?", today)
  end

  # 期限切れでないロット（期限なし、または期限が今日以降）
  def self.not_expired(today = Date.current)
    where("expiry_date IS NULL OR expiry_date >= ?", today)
  end

  # ロット（商品 × 棚 × 賞味期限）の検索。在庫の一意キーそのもので、
  # 入庫・在庫移動・在庫登録の「既存ロットへ合算」はこの検索を共有する
  def self.lot_for(product_id:, shelf_id:, expiry_date:)
    find_by(product_id: product_id, shelf_id: shelf_id, expiry_date: expiry_date)
  end

  # 商品ごとの全倉庫合計の引当可能数（{ product_id => 数量 }）。
  # ロットごとに #allocatable_quantity で丸めてから合計するのが定義で、
  # 欠品シミュレーション・在庫日数レポートなどの集計はここを共有する。
  # 在庫のない商品はキーを持たず、参照すると0になる
  def self.allocatable_totals_by_product
    select(:product_id, :quantity, :allocated_quantity, :expired_quantity)
      .each_with_object(Hash.new(0)) do |stock, totals|
        totals[stock.product_id] += stock.allocatable_quantity
      end
  end

  # 指定した倉庫にある在庫（棚→ロケーション経由で絞り込む）
  scope :in_warehouse, ->(warehouse_id) {
    joins(shelf: :location).where(locations: { warehouse_id: warehouse_id })
  }

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :allocated_quantity, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :expired_quantity, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :lot_number, uniqueness: true, allow_nil: true
  # 在庫は「商品 × 棚 × 賞味期限（ロット）」で一意。期限が違えば別ロットになる
  validates :shelf_id, uniqueness: { scope: %i[product_id expiry_date] }
  validate :quantity_not_below_allocated

  # 商品単位の集計（product_stocks）を合計に追随させる
  after_save :sync_product_stock
  after_destroy :sync_product_stock

  # ロット番号はシステムが自動採番する（LotNumber が形式のSSOT）
  after_create :assign_lot_number

  # 所属する倉庫（棚→ロケーション→倉庫）
  def warehouse
    shelf.location.warehouse
  end

  private

  # Webhook の更新イベントの振り分け（WebhookNotifiable のオーバーライド）。
  # 引当・出庫による内部更新（引当済み数が変わる変更）は業務イベント側で
  # 通知するため、在庫そのものの編集（数量・商品・棚の変更）だけを発火する
  def webhook_update_event
    return if saved_change_to_allocated_quantity?
    return if saved_change_to_expired_quantity?
    return "stock.updated" if saved_change_to_quantity?
    return "stock.updated" if (saved_changes.keys & %w[product_id shelf_id expiry_date]).any?

    nil
  end

  def quantity_not_below_allocated
    return if allow_quantity_below_allocated
    return if quantity.nil? || allocated_quantity.nil?
    return if quantity >= allocated_quantity

    errors.add(:quantity, "は引当済み数（#{allocated_quantity}）以上にしてください")
  end

  def assign_lot_number
    return if lot_number.present?

    update!(lot_number: LotNumber.for_stock(self))
  end

  def sync_product_stock
    ProductStock.sync_for!(product, shelf.location.warehouse)
  end

  # 一覧・CSVエクスポート共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[code name location_id warehouse_id].freeze

  # 在庫一覧の検索（商品コード・商品名は部分一致、いずれも任意）
  def self.search(code: nil, name: nil, location_id: nil, warehouse_id: nil)
    scope = includes(product: [], shelf: { location: :warehouse })
            .joins(product: [], shelf: { location: :warehouse })
            .order("warehouses.code", "products.code", "locations.code", "shelves.code",
                   "stocks.expiry_date ASC NULLS LAST", "stocks.lot_number")
    scope = scope.where("products.code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("products.name ILIKE ?", "%#{name}%") if name.present?
    scope = scope.where(locations: { id: location_id }) if location_id.present?
    scope = scope.where(locations: { warehouse_id: warehouse_id }) if warehouse_id.present?
    scope
  end
end
