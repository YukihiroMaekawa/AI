# frozen_string_literal: true

# 注文（ヘッダー）。顧客・配送先・配送予定日・配送業者・支払い方法と明細
# （商品×個数、単価・税率は注文時点のスナップショット）を持つ。
#
# 責務の分割:
# - 金額計算: Orders::OrderAmount（明細だけから決まる純粋な計算）
# - 箱の状態からのステータス導出: OrderBoxStatus
# - ポイントの配線と検証: OrderPointHandling（残高増減は Customers::CustomerPoints）
# - 検索・並び順・遅延判定: OrderSearch
# ここには関連・定数・基本検証と、注文そのものの状態判定・明細の
# 組み立て（単価スナップショットの引き継ぎ）だけを残す。
class Order < ApplicationRecord
  include LabeledOptions
  include NormalizesLines
  include HasLines
  include WebhookNotifiable
  include AuditLoggable
  include HasLabels
  include OrderBoxStatus
  # クーポン確定（割引額の算出）をポイント上限の検証より先に走らせるため、
  # OrderCouponHandling を OrderPointHandling より前に置く
  include OrderCouponHandling
  include OrderPointHandling
  include OrderSearch
  # カード決済（Stripe）の状態判定・遷移と決済済み注文の保護
  include OrderCardPayment

  has_label :status
  has_label :payment_method
  has_label :payment_status
  has_label :delivery_time_slot

  # 配送先の個人情報は監査ログの変更前後の値に含めない
  audit_excluded_attributes %i[
    recipient_name recipient_address recipient_phone recipient_latitude recipient_longitude
  ]

  # HasLines の差分宣言（明細の関連名と、変更を禁止するステータス・文言）
  self.lines_association = :order_lines
  # 編集できるのは未出荷のみ（APIの変更可否と共通）。引当以降は明細・
  # 引当・箱・売上・返品履歴が連動するため、内容変更は一切受け付けない
  self.locked_statuses = %w[allocated packed partially_shipped shipped ticket_issued
                            partially_returned fully_returned cancelled]
  self.locked_message = "未出荷以外の注文は変更できません。引当済みの場合は先に引当を取り消してください"
  # 引当・引当取消の遷移では倉庫も、出荷完了では付与ポイントもシステム側で付け替える
  self.locked_exempt_attributes = %w[status warehouse_id earned_points points_earned_at
                                     payment_status stripe_setup_session_id
                                     stripe_customer_id stripe_payment_method_id
                                     card_authorized_at stripe_payment_intent_id
                                     paid_amount paid_at ticket_issued_at
                                     arrival_window_start_at arrival_window_end_at updated_at]
  # 顧客は必須（画面・CSV・APIの全経路で顧客コードを指定する）
  belongs_to :customer
  has_many :point_transactions, dependent: :nullify
  # 売上データ（出荷完了時に明細単位で計上。注文を削除しても売上は残す）
  has_many :sales_records, dependent: :nullify
  # 引当時に決まる出荷元倉庫（未引当は nil）。1注文の引当は単一倉庫内のみ
  belongs_to :warehouse, optional: true
  has_many :order_lines, -> { order(:id) }, dependent: :destroy, inverse_of: :order
  has_many :ticket_issuances, through: :order_lines
  has_many :allocations, through: :order_lines
  # 紐付いた問い合わせ（注文削除時は紐付けだけ外し、履歴は残す）
  has_many :inquiries, dependent: :nullify
  has_one :ticket_application, dependent: :restrict_with_error

  STATUSES = {
    "pending" => "未出荷",
    "allocated" => "引当済",
    "packed" => "箱割り済",
    "partially_shipped" => "一部出荷済み",
    "shipped" => "出荷済",
    "ticket_issued" => "発券済",
    "partially_returned" => "一部返品",
    "fully_returned" => "全返品",
    "cancelled" => "キャンセル"
  }.freeze

  enum :status, { pending: "pending", allocated: "allocated", packed: "packed",
                  partially_shipped: "partially_shipped", shipped: "shipped",
                  ticket_issued: "ticket_issued",
                  partially_returned: "partially_returned",
                  fully_returned: "fully_returned", cancelled: "cancelled" }, validate: true

  scope :with_inventory_lines, -> {
    where(id: OrderLine.joins(product_variant: :product_registry)
                       .where(product_registries: { artist_ticket: false })
                       .select(:order_id))
  }

  # 箱の状態から導出されるステータス（出庫・返品の進み具合で決まる）
  BOX_DERIVED_STATUSES = %w[packed partially_shipped shipped
                            partially_returned fully_returned].freeze
  # 遅延アラートの対象外ステータス（履行が完了しているものとキャンセル。
  # 一部出荷済みは未出庫の箱が残るため遅延の対象に含める）
  NON_OVERDUE_STATUSES = %w[shipped ticket_issued partially_returned
                            fully_returned cancelled].freeze

  # 自分の商品が入っている箱（まとめ出荷では他注文と共通の箱も含む）。
  # 箱の order_id は代表注文を指すため、所属は箱明細→引当→注文明細で辿る。
  has_many :shipment_box_items, through: :allocations
  has_many :shipment_box_inserts, dependent: :destroy
  # reorder: through 先（注文明細）の既定の並び順を引き継ぐと
  # DISTINCT と競合して PostgreSQL がエラーになるため、並び順を置き換える
  has_many :shipment_boxes, -> { distinct.reorder("shipment_boxes.sequence", "shipment_boxes.id") },
           through: :shipment_box_items, source: :shipment_box

  CARRIERS = {
    "yamato" => "ヤマト運輸",
    "sagawa" => "佐川急便",
    "japan_post" => "日本郵便",
    "seino" => "西濃運輸"
  }.freeze

  # 配送業者の既定値（SSoT）。未指定（nil・空）の注文はこの業者として扱う。
  DEFAULT_CARRIER = "yamato"

  DELIVERY_TIME_SLOTS = {
    "morning" => "午前中",
    "14_16" => "14時〜16時",
    "16_18" => "16時〜18時",
    "18_20" => "18時〜20時",
    "19_21" => "19時〜21時"
  }.freeze

  # 支払い方法（SSoT）。必須項目で、画面・CSV・APIの全経路で指定する。
  # クレジットカードは注文時にカード登録＋1円与信、出庫後にバッチ決済し、
  # 決済状態は OrderCardPayment が持つ。他の方法は記録のみで決済処理は持たない。
  PAYMENT_METHODS = {
    "credit_card" => "クレジットカード",
    "bank_transfer" => "銀行振込",
    "cash_on_delivery" => "代金引換",
    "convenience_store" => "コンビニ決済"
  }.freeze

  enum :payment_method, { credit_card: "credit_card", bank_transfer: "bank_transfer",
                          cash_on_delivery: "cash_on_delivery",
                          convenience_store: "convenience_store" },
       validate: true

  # 一覧・CSVエクスポート共通の絞り込みキー（ListFilters が参照する正。
  # 絞り込み自体は OrderSearch.filtered が担う）
  FILTER_KEYS = %i[order_number customer_id product_variant_id recipient_name status
                   delivery_from delivery_to].freeze

  # フォーム・CSV・APIから空文字で来た支払い方法は未指定（nil）として扱い、
  # 必須検証で弾く
  before_validation do
    self.payment_method = nil if payment_method.blank?
    self.delivery_time_slot = nil if delivery_time_slot.blank?
  end

  validates :order_number, presence: true, uniqueness: true
  validates :carrier, inclusion: { in: CARRIERS.keys }, allow_blank: true
  validates :recipient_name, presence: true
  validates :recipient_address, presence: true
  validates :delivery_date, presence: true
  validates :payment_method, presence: true
  validates :delivery_time_slot, inclusion: { in: DELIVERY_TIME_SLOTS.keys }, allow_nil: true
  validates :recipient_latitude,
            numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 },
            allow_nil: true
  validates :recipient_longitude,
            numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 },
            allow_nil: true
  validate :recipient_coordinates_must_be_complete
  validate :recipient_coordinates_must_be_numeric

  # 引当できる状態か（未出荷）。画面の操作出し分けはこの判定を正とし、
  # フロントはステータス文字列で判定しない
  def awaiting_allocation?
    pending?
  end

  def ticket_lines
    order_lines.select { |line| line.product_variant.ticket_product? }
  end

  def digital_ticket_lines
    ticket_lines.select do |line|
      line.product_variant.ticket_issuance_method.in?(%w[qr convenience_store])
    end
  end

  def has_unissued_digital_ticket_lines?
    digital_ticket_lines.any? && !tickets_issued?
  end

  def has_ticket_lines?
    ticket_lines.any?
  end

  def tickets_issued?
    ticket_issued_at.present?
  end

  def ticket_issuable?
    digital_ticket_lines.any? && !tickets_issued? && !cancelled?
  end

  def ticket_issuance_status_label
    return if digital_ticket_lines.empty?
    return "発券済" if tickets_issued?

    "未発券"
  end

  # 内容を編集できる状態か（未出荷のみ。画面の操作出し分けとAPIで共通）。
  # 決済済みは金額条件が確定しているため、明細の作り直し編集は受け付けない
  def editable?
    pending? && !payment_paid? && !tickets_issued?
  end

  # 物理削除できる状態か（未出荷・キャンセルのみ。引当以降は引当済み数・
  # 箱・履歴を壊すため、引当取消などで未出荷に戻してから削除する）。
  # 決済済みは決済記録を消さないため削除できない
  def deletable?
    (pending? || cancelled?) && !payment_paid? && !tickets_issued?
  end

  # 箱割りできる状態か（引当済）
  def packable?
    allocated?
  end

  # 注文をキャンセルする（未出荷のみ）。注文行をロックしてから状態を
  # 確認し直すため、引当との同時実行でも両方は通らない。
  # キャンセルできたら true、未出荷でなければ false を返す
  def cancel!
    transaction do
      lock!
      # 決済済みのキャンセルは返金が伴うため受け付けない（返金は範囲外）
      return false unless pending? && !payment_paid? && !tickets_issued?

      update!(status: :cancelled)
      true
    end
  end

  # 明細を差し替えないヘッダーだけの更新（APIの明細なし更新）。
  # 注文行をロックしてからDBの最新値を読み直し、未出荷かを確認して
  # 更新する。使用ポイントの差分精算は読み込み時点の used_points_was
  # から計算するため、ロックなしで並行更新すると同じ差分を二重に
  # 精算してしまう。ロック順はキャンセル（cancel!）と同じ
  # 注文→顧客に統一し、デッドロックを避ける。
  # 更新できたら true、未出荷でなければ false を返す。
  # 検証エラー時は ActiveRecord::RecordInvalid を raise する
  def update_header(attributes)
    transaction do
      lock!
      return false unless pending?

      update!(attributes)
      true
    end
  end

  # 金額計算（Orders::OrderAmount へ委譲。金額未確定の扱いもそちらが正）
  def amount_calculation
    Orders::OrderAmount.new(order_lines, used_points: used_points)
  end

  def inventory_managed_lines
    order_lines.select { |line| line.product_variant.inventory_managed? }
  end

  delegate :priced?, :subtotal, :tax_breakdown, :tax_total, :discount_total,
           :total_before_points, :point_discount_amount, :total_amount,
           to: :amount_calculation

  # 明細の組み立て（HasLines のオーバーライド）。編集で明細を作り直すとき、
  # 既存明細にある商品は単価・税率のスナップショットを引き継ぎ、
  # 価格改定で既存注文の金額が変わらないようにする。
  # 新しく追加された商品は OrderLine 側で現在価格が写される
  def build_lines(lines)
    snapshots = @line_snapshots || {}
    super(lines.map do |line|
      snapshot = snapshots[line[:product_variant_id].to_i]
      snapshot ? line.merge(snapshot) : line
    end)
  end

  # 明細差し替え更新（HasLines のオーバーライド）。作り直しで消える前に
  # 既存明細の単価・税率と、確定済みクーポンのスナップショットを控えておく
  # （同じ商品の明細は確定済みクーポンを引き継ぎ、割引額だけ再計算する）
  def update_with_lines(attributes, lines)
    if tickets_issued?
      errors.add(:base, "発券済みの注文は編集できません")
      raise ActiveRecord::RecordInvalid, self
    end

    if payment_paid?
      errors.add(:base, "決済済みの注文は編集できません")
      raise ActiveRecord::RecordInvalid, self
    end

    @line_snapshots = order_lines.to_h do |line|
      [ line.product_variant_id,
        { unit_price: line.unit_price, tax_rate: line.tax_rate,
          coupon_id: line.coupon_id, coupon_code: line.coupon_code,
          coupon_discount_type: line.coupon_discount_type,
          coupon_discount_value: line.coupon_discount_value,
          coupon_discount_amount: line.coupon_discount_amount } ]
    end
    # 明細が変わっても登録済みカードはそのまま使える
    # （決済金額は出庫後のバッチで確定金額を使うため）
    super(attributes, lines)
  ensure
    @line_snapshots = nil
  end

  # 実効の配送業者（未指定なら既定値）
  def effective_carrier
    carrier.presence || DEFAULT_CARRIER
  end

  def carrier_label
    CARRIERS[effective_carrier]
  end

  def arrival_window_label
    return if arrival_window_start_at.blank? || arrival_window_end_at.blank?

    "#{arrival_window_start_at.in_time_zone.strftime("%H:%M")}〜" \
      "#{arrival_window_end_at.in_time_zone.strftime("%H:%M")}"
  end

  def self.carrier_options
    hash_options(CARRIERS)
  end

  private

  def recipient_coordinates_must_be_complete
    latitude_present = recipient_latitude_before_type_cast.present?
    longitude_present = recipient_longitude_before_type_cast.present?
    return if latitude_present == longitude_present

    errors.add(:recipient_latitude, "緯度と経度を両方入力してください")
  end

  def recipient_coordinates_must_be_numeric
    {
      recipient_latitude: recipient_latitude_before_type_cast,
      recipient_longitude: recipient_longitude_before_type_cast
    }.each do |attribute, value|
      next if value.blank? || public_send(attribute).present?

      errors.add(attribute, :not_a_number)
    end
  end

  # 明細差し替え後のフック（HasLines）。明細だけの変更でも Webhook の
  # order.updated を発火させるため、判定用フラグを立て、ヘッダーに変更が
  # なければ after_commit が発火しないので touch で保証する
  def after_lines_replaced
    @webhook_lines_replaced = true
    touch if saved_changes.except("updated_at").empty?
  end

  # Webhook の更新イベントの振り分け（WebhookNotifiable のオーバーライド）。
  # - ステータスが cancelled へ変わったら order.cancelled
  # - ヘッダー（ステータス・倉庫を除く）または明細が変わったら order.updated
  # - ステータス遷移だけの更新は業務イベント（引当・箱割り・出庫など）側で通知するため発火しない
  def webhook_update_event
    # フラグは1回の保存に対するものなので、判定したらクリアする
    lines_replaced = @webhook_lines_replaced
    @webhook_lines_replaced = false
    return "order.cancelled" if saved_change_to_status? && cancelled?
    return "order.updated" if lines_replaced || (saved_changes.keys - %w[status warehouse_id updated_at]).any?

    nil
  end
end
