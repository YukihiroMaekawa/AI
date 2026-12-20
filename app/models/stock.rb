# frozen_string_literal: true

class Stock < ApplicationRecord
  include WebhookNotifiable
  include AuditLoggable
  include StockSearch

  belongs_to :product_variant
  belongs_to :shelf
  has_many :allocations, dependent: :restrict_with_error
  has_many :stock_disposals, dependent: :restrict_with_error
  # 棚卸し明細はスナップショットを持つため、在庫行の削除では紐付けだけ外す
  has_many :stocktaking_lines, dependent: :nullify

  # 廃棄（Inventory::StockDisposer）と返品の在庫戻し（Shipping::ReturnRestocker）だけが立てるフラグ。
  # 通常は在庫数が引当済み数を下回らないよう検証するが、引当済み分の廃棄では
  # 在庫数だけを減らし、廃棄後のロットへの在庫戻しでも下回ったままのことが
  # あるため、その経路に限って検証を外す（出庫時に在庫不足エラーとして表面化する）
  attr_accessor :allow_quantity_below_allocated

  # 引当可能数（在庫数 − 引当済み数。引当済み数はカラムで管理する）
  def available_quantity
    quantity - allocated_quantity
  end

  # 引当可能数（マイナスは0に丸める）。引当プランの合計と一覧用集計で共有するルール。
  # 期限切れ数（Inventory::ExpiredStockRefresher が管理）は引当対象外として差し引く
  def allocatable_quantity
    [ available_quantity - expired_quantity, 0 ].max
  end

  # 賞味期限を過ぎているロットかどうか（期限なしは対象外）
  def expired?(today: Date.current)
    expiry_date.present? && expiry_date < today
  end

  # 期限接近アラートの対象範囲（賞味期限の何日前から警告するか）。
  # 判定はここが正で、ダッシュボード表示もこの定数を参照する
  EXPIRY_ALERT_DAYS = 7

  # 賞味期限までの残り日数（期限なしは nil。期限切れは負数で、
  # 絶対値が超過日数になる。当日期限は0）
  def days_until_expiry(today = Date.current)
    return nil if expiry_date.blank?

    (expiry_date - today).to_i
  end

  # 期限接近アラート対象のロット（賞味期限が within_days 日以内、
  # 期限切れ済みも含む。残数が残っているものだけ。引当済み分や
  # 期限切れ分も残数に含まれるため、対象判定は在庫数そのもので行う）。
  # 期限の早い順（同期限はロット番号順）。
  # ダッシュボードは既定の EXPIRY_ALERT_DAYS、AIアシスタントは
  # 質問に応じて within_days を変えて同じ判定を使う
  def self.expiry_alerts(today = Date.current, within_days: EXPIRY_ALERT_DAYS)
    where(expiry_date: ..(today + within_days))
      .where(quantity: 1..)
      .includes(product_variant: :product, shelf: { location: :warehouse })
      .order(:expiry_date, :lot_number, :id)
  end

  # 期限切れのロット（#expired? のクエリ版。期限切れ数再計算の対象）
  def self.expired(today = Date.current)
    where("expiry_date < ?", today)
  end

  # 期限切れでないロット（期限なし、または期限が今日以降）
  def self.not_expired(today = Date.current)
    where("expiry_date IS NULL OR expiry_date >= ?", today)
  end

  # ロット（SKU × 棚 × 賞味期限）の検索。在庫の一意キーそのもので、
  # 入庫・在庫移動・在庫登録の「既存ロットへ合算」はこの検索を共有する
  def self.lot_for(product_variant_id:, shelf_id:, expiry_date:)
    find_by(product_variant_id: product_variant_id, shelf_id: shelf_id, expiry_date: expiry_date)
  end

  # ロットへ数量を加算する。既存ロットがあれば行ロックを取ってから合算し、
  # 無ければ新規作成する（ロット番号は自動採番）。入庫確定・在庫移動・
  # 返品の在庫戻し・在庫登録の加算経路はここを共有する。
  # ロック順序の調整（複数行を id 順にロックする等）は呼び出し側の責務で、
  # 既にロック済みの行をここで再度ロックしても問題ない。
  # 期限切れ数は保存時の同期（sync_expired_quantity）で即時反映される。
  # 同じロットを同時に新規作成した場合は一意制約（または一意性検証）で
  # 競合するため、セーブポイントで受けて既存ロットへ合算し直す。
  # 加算は在庫移動台帳にも同じトランザクションで記録する。movement_kind は
  # 理由（入庫・棚移動（入）・返品戻し・在庫登録）で、呼び出し側が渡す
  def self.add_to_lot!(product_variant_id:, shelf_id:, expiry_date:, quantity:,
                       allow_quantity_below_allocated: false,
                       movement_kind: "registration", reference_label: nil)
    transaction do
      stock = add_to_lot_without_movement!(product_variant_id: product_variant_id, shelf_id: shelf_id,
                                           expiry_date: expiry_date, quantity: quantity,
                                           allow_quantity_below_allocated: allow_quantity_below_allocated)
      Inventory::StockMovementRecorder.call(stock: stock, kind: movement_kind,
                                            quantity_delta: quantity.to_i,
                                            reference_label: reference_label)
      stock
    end
  end

  def self.add_to_lot_without_movement!(product_variant_id:, shelf_id:, expiry_date:, quantity:,
                                        allow_quantity_below_allocated:)
    stock = lot_for(product_variant_id: product_variant_id, shelf_id: shelf_id, expiry_date: expiry_date)
    return add_to_existing_lot!(stock, quantity, allow_quantity_below_allocated) if stock

    begin
      transaction(requires_new: true) do
        create!(product_variant_id: product_variant_id, shelf_id: shelf_id, expiry_date: expiry_date,
                quantity: quantity)
      end
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid => e
      # 一意性以外の検証エラー（数量不正など）は競合ではないのでそのまま出す
      if e.is_a?(ActiveRecord::RecordInvalid) &&
         !e.record.errors.of_kind?(:shelf_id, :taken)
        raise
      end

      stock = lot_for(product_variant_id: product_variant_id, shelf_id: shelf_id, expiry_date: expiry_date)
      raise unless stock

      add_to_existing_lot!(stock, quantity, allow_quantity_below_allocated)
    end
  end
  private_class_method :add_to_lot_without_movement!

  def self.add_to_existing_lot!(stock, quantity, allow_quantity_below_allocated)
    stock.lock!
    stock.allow_quantity_below_allocated = allow_quantity_below_allocated
    stock.update!(quantity: stock.quantity + quantity.to_i)
    stock
  end
  private_class_method :add_to_existing_lot!

  # SKUごとの全倉庫合計の引当可能数（{ product_variant_id => 数量 }）。
  # ロットごとに #allocatable_quantity で丸めてから合計するのが定義で、
  # 欠品シミュレーション・在庫日数レポートなどの集計はここを共有する。
  # 在庫のないSKUはキーを持たず、参照すると0になる
  # product_variant_ids を渡すと対象SKUだけに絞る（AI照会のように表示対象が
  # 限られる場合に全在庫を集計しないため）。集計はSQL側で行い、
  # ロットごとの丸め（#allocatable_quantity）と同じ GREATEST を使う
  def self.allocatable_totals_by_product_variant(product_variant_ids: nil)
    scope = product_variant_ids ? where(product_variant_id: product_variant_ids) : all
    totals = scope.group(:product_variant_id).sum(
      Arel.sql("GREATEST(quantity - allocated_quantity - expired_quantity, 0)")
    )
    Hash.new(0).merge!(totals)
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
  # 在庫は「SKU × 棚 × 賞味期限（ロット）」で一意。期限が違えば別ロットになる
  validates :shelf_id, uniqueness: { scope: %i[product_variant_id expiry_date] }
  validate :quantity_not_below_allocated
  validate :inventory_managed_variant

  # 期限切れ数の即時同期。期限切れロットは残数全量が期限切れ数、
  # そうでなければ0という定義（Inventory::ExpiredStockRefresher と同じ）を、
  # 在庫数・賞味期限が変わる保存のたびに適用する。入庫・登録・移動・
  # 編集・取消・出庫など、経路によらず期限切れ数が即時反映され、
  # 日次ワーカーは「日付が過ぎて新たに期限切れになった分」の
  # 反映だけを担う。
  # 期限切れ数を明示的に指定した保存（廃棄の調整、再計算ワーカー、
  # テストデータ作成など）はその値を尊重し、同期しない
  before_save :sync_expired_quantity, if: :expired_quantity_sync_needed?
  after_save :clear_expired_quantity_assignment

  # SKU単位の集計（product_variant_stocks）を合計に追随させる
  after_save :sync_product_variant_stock
  after_destroy :sync_product_variant_stock

  # ロット番号はシステムが自動採番する（Inventory::LotNumber が形式のSSOT）
  after_create :assign_lot_number

  # 所属する倉庫（棚→ロケーション→倉庫）
  def warehouse
    shelf.location.warehouse
  end

  # 明示的な期限切れ数の指定を記録する（sync_expired_quantity の判定用）。
  # DBからの読み込みやデフォルト値では呼ばれない
  def expired_quantity=(value)
    @expired_quantity_assigned = true
    super
  end

  private

  def expired_quantity_sync_needed?
    return false if @expired_quantity_assigned

    will_save_change_to_quantity? || will_save_change_to_expiry_date?
  end

  def sync_expired_quantity
    self.expired_quantity = expired? && quantity.to_i.positive? ? quantity : 0
    # 同期で立てたフラグは保存完了後に下ろす（明示指定ではないため）
    @expired_quantity_assigned = false
  end

  def clear_expired_quantity_assignment
    @expired_quantity_assigned = false
  end

  # Webhook の更新イベントの振り分け（WebhookNotifiable のオーバーライド）。
  # 引当・出庫による内部更新（引当済み数が変わる変更）は業務イベント側で
  # 通知するため、在庫そのものの編集（数量・商品・棚の変更）だけを発火する
  def webhook_update_event
    return if saved_change_to_allocated_quantity?
    return "stock.updated" if saved_change_to_quantity?
    return "stock.updated" if (saved_changes.keys & %w[product_variant_id shelf_id expiry_date]).any?

    # 期限切れ数だけの変更（再計算・即時同期のみ）は発火しない。
    # 在庫数・賞味期限の変更に伴って期限切れ数も変わった場合は
    # 上の分岐で発火する
    nil
  end

  def quantity_not_below_allocated
    return if allow_quantity_below_allocated
    return if quantity.nil? || allocated_quantity.nil?
    return if quantity >= allocated_quantity

    errors.add(:quantity, "は引当済み数（#{allocated_quantity}）以上にしてください")
  end

  def inventory_managed_variant
    return if product_variant.nil? || product_variant.inventory_managed?

    errors.add(:product_variant, "チケット商品は在庫登録できません")
  end

  def assign_lot_number
    return if lot_number.present?

    update!(lot_number: Inventory::LotNumber.for_stock(self))
  end

  def sync_product_variant_stock
    ProductVariantStock.sync_for!(product_variant, shelf.location.warehouse)
  end

  # 一覧・CSVエクスポート共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[code name location_id warehouse_id].freeze
end
