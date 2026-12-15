# frozen_string_literal: true

class Product < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
  include AuditLoggable
  include HasLabels

  has_label :packing_type, as: :packing

  # 既定仕入先（発注時に商品を選ぶと発注先へ自動補完される。任意項目）
  belongs_to :default_supplier, class_name: "Supplier", optional: true
  # 商品企画（任意。未設定なら常時販売可。期間外の企画の商品は注文登録不可）
  belongs_to :product_plan, optional: true
  # 商品特性（色×サイズごとのSKU行）。代表特性は保存時に自動で用意する
  has_many :product_variants, dependent: :destroy, inverse_of: :product, autosave: false, validate: false
  has_many :stocks, dependent: :restrict_with_error
  has_many :order_lines, dependent: :restrict_with_error
  has_many :inbound_schedule_lines, dependent: :restrict_with_error
  has_many :purchase_order_lines, dependent: :restrict_with_error
  has_many :product_stocks, dependent: :destroy
  # クーポン情報の紐付け（クーポンフラグのある商品だけ。期間重複は禁止）
  has_many :product_coupons, dependent: :destroy, inverse_of: :product
  has_many :coupons, through: :product_coupons
  # 売上データ（商品を削除しても計上済み売上はスナップショットで残す）
  has_many :sales_records, dependent: :nullify
  # 商品画像（1枚）。保存先は開発・テストがローカル、本番が GCS
  has_one_attached :image

  # 画像の形式・サイズ上限（SSoT。画面の accept 表示もここから渡す）
  IMAGE_CONTENT_TYPES = %w[image/png image/jpeg image/gif image/webp].freeze
  IMAGE_MAX_BYTE_SIZE = 5.megabytes

  # 編集画面の「画像を削除する」チェック（保存はしない入力用）
  attribute :remove_image, :boolean, default: false
  # 監査ログに画像の変更前後のファイル名を残すための記録用（保存はしない）
  attribute :image_filename, :string

  PACKING_TYPES = {
    "small" => "小箱",
    "medium" => "中箱",
    "large" => "大箱",
    "fragile" => "壊れ物（専用梱包）"
  }.freeze

  # 取扱フラグの表示名（SSoT）。梱包区分とは独立したフラグで、
  # 危険物は通常品と同梱せず危険物同士だけで箱を作り、割れ物は伝票表示のみ。
  # 表示順は危険物を先にする
  HANDLING_LABELS = {
    hazardous: "危険物",
    fragile: "割れ物"
  }.freeze

  # バッジの色もサーバーが決める（フロントでラベル名を比較して色付けしない）
  HANDLING_COLORS = {
    hazardous: "red",
    fragile: "orange"
  }.freeze

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
  validates :category, presence: true
  validates :weight_grams, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :packing_type, presence: true, inclusion: { in: PACKING_TYPES.keys }
  # 容積率の上限は箱の容量（Shipping::BoxCapacity::CAPACITY）と一致する
  validates :volume_rate, numericality: { only_integer: true,
                                            greater_than_or_equal_to: 1,
                                            less_than_or_equal_to: Shipping::BoxCapacity::CAPACITY },
            allow_nil: true
  # 在庫下限数（在庫アラートのしきい値）。未設定ならアラート対象外
  validates :low_stock_threshold, numericality: { only_integer: true,
                                                  greater_than_or_equal_to: 0 },
            allow_nil: true
  # 販売価格（税抜、円）。未設定（nil）でも登録でき、その商品を含む注文の
  # 金額は「未設定」として扱う。税率は価格の有無にかかわらず必ず持つ
  validates :price, numericality: { only_integer: true,
                                    greater_than_or_equal_to: 0 },
            allow_nil: true
  validates :tax_rate, presence: true, inclusion: { in: ->(_) { TaxCalculator::RATES } }

  validate :delivery_flags_exclusive
  validate :coupon_flag_kept_while_linked
  validate :default_variant_valid
  after_save :sync_default_variant
  validate :image_format_and_size

  before_validation :touch_for_image_removal
  before_save :remember_image_replacement
  after_commit :purge_image_if_requested, on: :update

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_not_referenced, prepend: true

  # 代表の商品特性（無ければ組み立てる。保存は商品保存時の同期で行う）
  def default_variant
    @default_variant ||= product_variants.ordered.first ||
                         product_variants.build(sku: code, sales_code: code)
  end

  def reload(*)
    @default_variant = nil
    super
  end

  # 商品戸籍（代表特性にぶら下がる属性情報。無ければ組み立てる）
  def product_registry
    variant = default_variant
    variant.product_registry || variant.build_product_registry
  end

  # 取扱属性は商品戸籍が保存先（従来のカラムからは移行済み）
  def hazardous
    product_registry.hazardous
  end

  def hazardous=(value)
    product_registry.hazardous = value
  end

  def hazardous?
    !!hazardous
  end

  def fragile
    product_registry.fragile
  end

  def fragile=(value)
    product_registry.fragile = value
  end

  def fragile?
    !!fragile
  end

  # 商品特性の編集用委譲（画面・APIは商品の項目として扱う）
  def sales_code
    default_variant.sales_code
  end

  def sales_code=(value)
    default_variant.sales_code = value.presence || code
  end

  def color
    default_variant.color
  end

  def color=(value)
    default_variant.color = value.presence
  end

  def size
    default_variant.size
  end

  def size=(value)
    default_variant.size = value.presence
  end

  # 注文登録できるか（企画未設定は常時可、企画ありは販売期間内のみ）
  def orderable_on?(date = Date.current)
    product_plan.nil? || product_plan.sellable_on?(date)
  end

  # 1箱に入る個数（容積率から導出。例: 容積率20 → 5個）。未設定なら nil
  # 計算ルールは Shipping::BoxCapacity に一元化されている
  def units_per_box
    Shipping::BoxCapacity.units_per_box(volume_rate)
  end

  # 商品画像の表示用パス（未登録なら nil）。一覧のサムネイルと
  # 編集画面の大きな表示は同じ画像を CSS で縮小して使う
  def image_path
    return nil unless image.attached?

    Rails.application.routes.url_helpers.rails_blob_path(image, only_path: true)
  end

  # 画像の差し替えを監査ログへ残すため、変更前後のファイル名を記録する
  def image=(attachable)
    previous_filename = image.attached? ? image.filename.to_s : nil
    super
    record_image_filename_change(previous_filename)
  end

  def remove_image=(value)
    previous_filename = image.attached? ? image.filename.to_s : nil
    super
    record_image_filename_change(previous_filename, removed: remove_image) if remove_image
  end

  # この商品の配送種別（箱割りで伝票を分ける単位）。
  # ShipmentBox::DELIVERY_TYPES のキーに対応する。両フラグの同時ONは
  # 検証とDB制約で禁止しているため、どちらか一方だけが付く
  def delivery_type
    return "mail" if mail_delivery
    return "cool" if cool_delivery

    "normal"
  end

  def label
    "#{code} #{name}"
  end

  # 付いている取扱フラグの表示名（例: ["危険物", "割れ物"]）
  def handling_labels
    HANDLING_LABELS.filter_map { |flag, label| label if public_send(flag) }
  end

  # 画面バッジ用（ラベルと色の組）
  def handling_badges
    HANDLING_LABELS.filter_map do |flag, label|
      { label: label, color: HANDLING_COLORS[flag] } if public_send(flag)
    end
  end

  # 全倉庫合計の未引当数（在庫数 − 引当済み数）。
  # 期限切れ分を含み、ロット単位の0丸めもしないため、実際に引当できる数
  # （Stock#allocatable_quantity の合計）とは別定義。在庫アラートの判定に使う。
  # 真実は商品×倉庫の集計（product_stocks）側にある
  def total_unallocated_quantity
    product_stocks.sum("quantity - allocated_quantity")
  end

  # 在庫アラート対象か（下限数が設定され、未引当数が下限を下回る）
  def low_stock?
    low_stock_threshold.present? && total_unallocated_quantity < low_stock_threshold
  end

  # 在庫アラート対象の商品一覧を商品コード順で返す。
  # 戻り値は [{ product:, unallocated_quantity: }]（unallocated_quantity は全倉庫合計の未引当数）。
  # limit を渡すと先頭からその件数だけに絞る（総件数は low_stock_alerts_count）
  def self.low_stock_alerts(limit: nil)
    scope = low_stock_alert_scope
              .select("products.*",
                      "COALESCE(SUM(product_stocks.quantity - " \
                      "product_stocks.allocated_quantity), 0) AS unallocated_quantity_value")
              .ordered
    scope = scope.limit(limit) if limit
    scope.map do |product|
      { product: product, unallocated_quantity: product.unallocated_quantity_value.to_i }
    end
  end

  # 在庫アラート対象の総件数。group / having 付きの count は
  # グループごとのハッシュになるため、サブクエリにして数える
  def self.low_stock_alerts_count
    from(low_stock_alert_scope.select("products.id"), :products).count
  end

  # 在庫アラート対象の絞り込み（下限設定のある全商品を読み込まずSQLで行う）
  def self.low_stock_alert_scope
    where.not(low_stock_threshold: nil)
         .left_joins(:product_stocks)
         .group("products.id")
         .having("COALESCE(SUM(product_stocks.quantity - " \
                 "product_stocks.allocated_quantity), 0) < products.low_stock_threshold")
  end
  private_class_method :low_stock_alert_scope

  def self.packing_type_options
    hash_options(PACKING_TYPES)
  end

  def self.tax_rate_options
    TaxCalculator.rate_options
  end

  scope :ordered, -> { order(:code) }

  # 一覧共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[code name category fragile hazardous coupon].freeze

  # 商品マスター一覧の検索（部分一致と取扱フラグ、いずれも任意）
  def self.search(code: nil, name: nil, category: nil, fragile: nil, hazardous: nil, coupon: nil)
    scope = ordered
    scope = scope.where("code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope = scope.where("category ILIKE ?", "%#{category}%") if category.present?
    if flag_param?(fragile) || flag_param?(hazardous)
      scope = scope.joins(product_variants: :product_registry)
      scope = scope.where(product_registries: { fragile: true }) if flag_param?(fragile)
      scope = scope.where(product_registries: { hazardous: true }) if flag_param?(hazardous)
      scope = scope.distinct
    end
    scope = scope.where(coupon: true) if flag_param?(coupon)
    scope
  end

  # 絞り込みパラメータが「フラグあり」を指すか（画面は "1"、API等は true を送る）
  def self.flag_param?(value)
    value == true || value == "1" || value == "true"
  end
  private_class_method :flag_param?

  private

  # メール便とクール便は排他。両方付くと箱割りの配送種別判定で
  # メール便が優先され、クール便の要件が黙って消えてしまう。
  # DBのcheck制約でも同じ条件を担保する
  def delivery_flags_exclusive
    return unless mail_delivery && cool_delivery

    errors.add(:cool_delivery, "はメール便対応と同時には設定できません")
  end

  # 代表特性の検証エラーは商品のエラーとして返す（画面の項目名に寄せる）
  def default_variant_valid
    variant = default_variant
    variant.sku = code if code.present?
    variant.sales_code = code if variant.sales_code.blank? && code.present?
    return if variant.valid?

    variant.errors.each do |error|
      next if error.attribute == :product

      errors.add(error.attribute == :sales_code ? :sales_code : :base, error.message)
    end
  end

  # 代表特性と商品戸籍を商品と一緒に保存する（SKU・販売金額は商品と同期）
  def sync_default_variant
    variant = default_variant
    variant.product = self
    variant.sku = code
    variant.sales_code = code if variant.sales_code.blank?
    variant.price = price
    variant.save!
    registry = variant.product_registry || variant.build_product_registry
    registry.product_variant = variant
    registry.save! if registry.new_record? || registry.changed?
  end

  # 画像は PNG / JPEG / GIF / WebP のみ、5MB まで
  def image_format_and_size
    return unless image.attached?

    unless IMAGE_CONTENT_TYPES.include?(image.blob.content_type)
      errors.add(:image, "は PNG / JPEG / GIF / WebP 形式の画像を指定してください")
    end
    return unless image.blob.byte_size > IMAGE_MAX_BYTE_SIZE

    errors.add(:image, "は #{IMAGE_MAX_BYTE_SIZE / 1.megabyte}MB 以下の画像を指定してください")
  end

  # 削除指定だけの更新でも保存と after_commit が走るよう更新時刻を進める
  # （remove_image は保存しない入力用のため、そのままでは変更なし扱いになる）
  def touch_for_image_removal
    self.updated_at = Time.zone.now if remove_image && persisted?
  end

  # この保存で画像が差し替えられたかを覚える（削除指定より差し替えを優先するため）
  def remember_image_replacement
    @image_replaced = attachment_changes.key?("image")
  end

  # 「画像を削除する」が指定された更新の確定後に実ファイルを消す。
  # 同じ更新で新しい画像が指定された場合は差し替えを優先して消さない
  def purge_image_if_requested
    return unless remove_image && image.attached?
    return if @image_replaced

    # purge は添付の削除で商品を touch し after_commit が再び走るため、
    # 先に削除指定を落として再帰を止める
    self.remove_image = false
    image.purge
  end

  # 監査ログ用のファイル名変更記録（変更前 → 変更後）
  def record_image_filename_change(previous_filename, removed: false)
    current_filename = removed ? nil : (image.attached? ? image.filename.to_s : nil)
    self.image_filename = previous_filename
    clear_attribute_changes([ :image_filename ])
    self.image_filename = current_filename
  end

  # クーポンが紐付いたままフラグを外すと紐付けの前提が崩れるため止める
  def coupon_flag_kept_while_linked
    return if coupon? || !persisted? || product_coupons.empty?

    errors.add(:coupon, "はクーポンが紐付いている間は外せません")
  end

  def ensure_not_referenced
    if stocks.exists? || order_lines.exists?
      errors.add(:base, "注文または在庫が存在する商品は削除できません")
    end
    errors.add(:base, "入庫予定が存在する商品は削除できません") if inbound_schedule_lines.exists?
    errors.add(:base, "発注が存在する商品は削除できません") if purchase_order_lines.exists?
    throw(:abort) if errors[:base].any?
  end
end
