# frozen_string_literal: true

class Order < ApplicationRecord
  include LabeledOptions
  include NormalizesLines
  include HasLines
  include WebhookNotifiable
  include AuditLoggable
  include HasLabels

  has_label :status

  # 配送先の個人情報は監査ログの変更前後の値に含めない
  audit_excluded_attributes %i[recipient_name recipient_address recipient_phone]

  # HasLines の差分宣言（明細の関連名と、変更を禁止するステータス・文言）
  self.lines_association = :order_lines
  self.locked_statuses = %w[allocated packed]
  self.locked_message = "引当済みの注文は変更できません。先に引当を取り消してください"
  # 顧客は必須（画面・CSV・APIの全経路で顧客コードを指定する）
  belongs_to :customer
  has_many :point_transactions, dependent: :nullify
  # 売上データ（出荷完了時に明細単位で計上。注文を削除しても売上は残す）
  has_many :sales_records, dependent: :nullify
  # 引当時に決まる出荷元倉庫（未引当は nil）。1注文の引当は単一倉庫内のみ
  belongs_to :warehouse, optional: true
  has_many :order_lines, -> { order(:id) }, dependent: :destroy, inverse_of: :order
  has_many :allocations, through: :order_lines
  # 紐付いた問い合わせ（注文削除時は紐付けだけ外し、履歴は残す）
  has_many :inquiries, dependent: :nullify

  STATUSES = {
    "pending" => "未出荷",
    "allocated" => "引当済",
    "packed" => "箱割り済",
    "shipped" => "出荷済",
    "partially_returned" => "一部返品",
    "fully_returned" => "全返品",
    "cancelled" => "キャンセル"
  }.freeze

  enum :status, { pending: "pending", allocated: "allocated", packed: "packed",
                  shipped: "shipped", partially_returned: "partially_returned",
                  fully_returned: "fully_returned", cancelled: "cancelled" }, validate: true

  # 箱の状態から導出されるステータス（出庫・返品の進み具合で決まる）
  BOX_DERIVED_STATUSES = %w[packed shipped partially_returned fully_returned].freeze
  # 遅延アラートの対象外ステータス（出荷が完了しているものとキャンセル）
  NON_OVERDUE_STATUSES = %w[shipped partially_returned fully_returned cancelled].freeze

  # 自分の商品が入っている箱（まとめ出荷では他注文と共通の箱も含む）。
  # 箱の order_id は代表注文を指すため、所属は箱明細→引当→注文明細で辿る。
  has_many :shipment_box_items, through: :allocations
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

  validates :order_number, presence: true, uniqueness: true
  validates :carrier, inclusion: { in: CARRIERS.keys }, allow_blank: true
  validates :recipient_name, presence: true
  validates :recipient_address, presence: true
  validates :delivery_date, presence: true
  validates :used_points, :earned_points,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :used_points_within_customer_balance, on: :create
  validate :customer_and_used_points_immutable, on: :update
  validate :cancelled_is_terminal, on: :update

  # ポイント利用は注文保存直前に残高から引き、台帳は保存後に残す
  before_create :redeem_points
  after_create :record_point_redemption
  # キャンセルへの遷移で利用ポイントを返す（入口を問わずモデルで担保する）
  after_update :refund_points_if_cancelled
  before_destroy :refund_points_before_destroy

  # 箱（伝票）がある注文は削除できない。まとめ出荷の共通箱を
  # 1注文の削除で壊さないためで、出荷履歴の保全も兼ねる
  before_destroy :ensure_no_shipment_boxes, prepend: true

  # 引当できる状態か（未出荷）。画面の操作出し分けはこの判定を正とし、
  # フロントはステータス文字列で判定しない
  def awaiting_allocation?
    pending?
  end

  # 箱割りできる状態か（引当済）
  def packable?
    allocated?
  end

  # 箱（伝票）が存在する状態か（箱割り済以降）
  def boxed?
    BOX_DERIVED_STATUSES.include?(status)
  end

  # 注文をキャンセルする（状態遷移）。可否の判定は呼び出し側が行う
  def cancel!
    update!(status: :cancelled)
  end

  # 出庫済みまたは返品済みの箱が1つでもあるか（箱割り取消の可否判定に使う。
  # 返品済みの箱は出庫を経ているため、出庫済みと同様に取消を止める）
  def any_box_shipped_or_returned?
    # 関連がロード済みだとメモリ上の古い状態を見るため、DBへ直接問い合わせる
    containing_boxes.where(status: %w[shipped returned]).exists?
  end

  # 自分の商品が入っている箱のスコープ（まとめ出荷の共通箱を含む）。
  # 集合の定義は shipment_boxes 関連が正（SSoT）で、ここはそのIDを
  # サブクエリにしたDB直接問い合わせ。関連がロード済みでもメモリ上の
  # 古い状態を見ず、常に最新状態で判定するために使う。
  # reorder(nil): 関連の並び順（sequence）は判定に不要で、DISTINCT と
  # 組み合わさるとサブクエリとして不正になるため外す。
  def containing_boxes
    ShipmentBox.where(id: shipment_boxes.reorder(nil).select(:id))
  end

  # 箱の状態から注文ステータスを再計算する（出庫・返品登録・返品取消の後に呼ぶ）。
  # - 未出庫（箱割り済）の箱が残っていれば箱割り済のまま
  # - 全箱が出庫完了（出庫済または返品済）したら、返品済の箱の割合で
  #   出荷済 / 一部返品 / 全返品 に分かれる
  # 箱割り前（未出荷・引当済）とキャンセルの注文には触らない。
  # 「全箱の状態」はDBへ問い合わせて判定する。メモリ上の関連は、
  # 関連ロード済みの order から別オブジェクトの箱を操作した場合に古くなるため。
  def refresh_status_from_boxes!
    return unless BOX_DERIVED_STATUSES.include?(status)

    # 関連がロード済みだと pluck がメモリ上の古い状態を返すため、DBへ直接問い合わせる。
    # まとめ出荷では「自分の商品が入った箱」の状態で判定する
    box_statuses = containing_boxes.pluck(:status).uniq
    return if box_statuses.empty?

    new_status =
      if box_statuses.include?("packed")
        "packed"
      elsif box_statuses.all? { |box_status| box_status == "returned" }
        "fully_returned"
      elsif box_statuses.include?("returned")
        "partially_returned"
      else
        "shipped"
      end
    previous_status = status
    update!(status: new_status) if status != new_status
    # 全箱の出荷が完了した遷移（箱割り済→出荷済/一部返品/全返品）で
    # 売上を計上し、ポイントを付与する。返品で付与を取り消すことはしない
    # （売上は返品登録時にマイナス計上する。SalesRecorder 参照）
    if previous_status == "packed" && %w[shipped partially_returned fully_returned].include?(new_status)
      SalesRecorder.record_sale!(self)
      CustomerPoints.earn!(self)
    end
  end

  # 金額が確定しているか（全明細に単価のスナップショットがあるか）。
  # 商品価格が未設定の明細を含む注文は金額未確定として扱い、
  # 金額は nil（画面では「未設定」）になる。0円とは区別する
  def priced?
    order_lines.any? && order_lines.all?(&:priced?)
  end

  # 税抜小計（明細金額の合計、円）。金額未確定なら nil
  def subtotal
    return nil unless priced?

    order_lines.sum(&:amount)
  end

  # 税率ごとの内訳（税率の高い順、計算ルールは TaxCalculator が正）。
  # 金額未確定なら空配列
  def tax_breakdown
    return [] unless priced?

    TaxCalculator.breakdown(order_lines)
  end

  # 税額合計（円）。金額未確定なら nil
  def tax_total
    return nil unless priced?

    TaxCalculator.tax_total(order_lines)
  end

  # 合計金額（税込、円）。金額未確定なら nil
  def total_amount
    return nil unless priced?

    subtotal + tax_total
  end

  # 明細の組み立て（HasLines のオーバーライド）。編集で明細を作り直すとき、
  # 既存明細にある商品は単価・税率のスナップショットを引き継ぎ、
  # 価格改定で既存注文の金額が変わらないようにする。
  # 新しく追加された商品は OrderLine 側で現在価格が写される
  def build_lines(lines)
    snapshots = @line_price_snapshots || {}
    super(lines.map do |line|
      snapshot = snapshots[line[:product_id].to_i]
      snapshot ? line.merge(snapshot) : line
    end)
  end

  # 明細差し替え更新（HasLines のオーバーライド）。作り直しで消える前に
  # 既存明細の単価・税率を控えておく
  def update_with_lines(attributes, lines)
    @line_price_snapshots = order_lines.to_h do |line|
      [ line.product_id, { unit_price: line.unit_price, tax_rate: line.tax_rate } ]
    end
    super
  ensure
    @line_price_snapshots = nil
  end

  # 配送予定日を過ぎても未出荷か（出荷済・一部返品・全返品・キャンセルは
  # 遅延に含めない。配送予定日当日はまだ遅延ではない）
  def overdue?(today = Time.zone.today)
    delivery_date.present? && NON_OVERDUE_STATUSES.exclude?(status) && delivery_date < today
  end

  # 遅延日数（配送予定日からの経過日数）
  def days_overdue(today = Time.zone.today)
    (today - delivery_date).to_i
  end

  # 業務処理・一覧の優先順（配送予定日の早い順、同日は登録順）。
  # 一括引当・箱割り・欠品シミュレーションと各一覧で共用し、
  # 在庫が足りないときは配送予定日の早い注文から処理される
  scope :in_delivery_order, -> { order(:delivery_date, :id) }

  # 遅延アラート対象の注文（配送予定日の古い＝遅延の大きい順）
  def self.overdue(today = Time.zone.today)
    where(delivery_date: ...today)
      .where.not(status: NON_OVERDUE_STATUSES)
      .order(:delivery_date, :order_number)
  end

  # 実効の配送業者（未指定なら既定値）
  def effective_carrier
    carrier.presence || DEFAULT_CARRIER
  end

  def carrier_label
    CARRIERS[effective_carrier]
  end

  def self.carrier_options
    hash_options(CARRIERS)
  end

  def self.status_options
    hash_options(STATUSES)
  end

  # 一覧・CSVエクスポート共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[order_number customer_id product_id recipient_name status
                   delivery_from delivery_to].freeze

  # 注文一覧の絞り込み（いずれも任意、部分一致は ILIKE）
  def self.filtered(order_number: nil, customer_id: nil, product_id: nil,
                    recipient_name: nil, status: nil, delivery_from: nil, delivery_to: nil)
    scope = includes(:customer, :warehouse, order_lines: :product)
    scope = scope.where(customer_id: customer_id) if customer_id.present?
    scope = scope.where("orders.order_number ILIKE ?", "%#{order_number}%") if order_number.present?
    if product_id.present?
      scope = scope.joins(:order_lines).where(order_lines: { product_id: product_id }).distinct
    end
    scope = scope.where("orders.recipient_name ILIKE ?", "%#{recipient_name}%") if recipient_name.present?
    scope = scope.where(status: status) if status.present?
    scope = scope.where(delivery_date: delivery_from..) if delivery_from.present?
    scope = scope.where(delivery_date: ..delivery_to) if delivery_to.present?
    scope
  end

  private

  # 登録時の利用ポイントは顧客残高の範囲内のみ。キャンセル済みで
  # 登録する注文ではポイントを使えない（返還済み状態との二重管理を避ける）
  def used_points_within_customer_balance
    return if used_points.to_i <= 0

    if cancelled?
      errors.add(:used_points, "はキャンセル済みの注文では使えません")
    elsif customer && customer.point_balance < used_points
      errors.add(:used_points, "がポイント残高（#{customer.point_balance}pt）を超えています")
    end
  end

  # 顧客と利用ポイントは登録時に精算済みのため、後から変更できない
  def customer_and_used_points_immutable
    if customer_id_changed?
      errors.add(:customer_id, "は注文登録後に変更できません")
    end
    errors.add(:used_points, "は注文登録後に変更できません") if used_points_changed?
  end

  # キャンセルは終端状態（返還済みポイントの再利用を防ぐ）
  def cancelled_is_terminal
    return unless status_was == "cancelled" && status != "cancelled"

    errors.add(:status, "はキャンセル後に変更できません")
  end

  def redeem_points
    throw(:abort) unless CustomerPoints.redeem_before_create(self)
  end

  def record_point_redemption
    CustomerPoints.record_redemption!(self)
  end

  def refund_points_if_cancelled
    return unless saved_change_to_status? && cancelled?

    CustomerPoints.refund!(self)
  end

  def refund_points_before_destroy
    CustomerPoints.refund!(self)
  end

  def ensure_no_shipment_boxes
    return unless containing_boxes.exists? || ShipmentBox.where(order_id: id).exists?

    errors.add(:base, "箱割り済みの注文は削除できません。先に箱割りを取り消してください")
    throw(:abort)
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
    if saved_change_to_status? && cancelled?
      "order.cancelled"
    elsif lines_replaced || (saved_changes.keys - %w[status warehouse_id updated_at]).any?
      "order.updated"
    end
  end
end
