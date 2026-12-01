# frozen_string_literal: true

class Order < ApplicationRecord
  include LabeledOptions
  include NormalizesLines
  include HasLines
  include WebhookNotifiable
  include AuditLoggable

  # HasLines の差分宣言（明細の関連名と、変更を禁止するステータス・文言）
  self.lines_association = :order_lines
  self.locked_statuses = %w[allocated packed]
  self.locked_message = "引当済みの注文は変更できません。先に引当を取り消してください"
  # 引当時に決まる出荷元倉庫（未引当は nil）。1注文の引当は単一倉庫内のみ
  belongs_to :warehouse, optional: true
  has_many :order_lines, -> { order(:id) }, dependent: :destroy, inverse_of: :order
  has_many :allocations, through: :order_lines

  STATUSES = {
    "pending" => "未出荷",
    "allocated" => "引当済",
    "packed" => "箱割り済",
    "shipped" => "出荷済",
    "cancelled" => "キャンセル"
  }.freeze

  enum :status, { pending: "pending", allocated: "allocated", packed: "packed",
                  shipped: "shipped", cancelled: "cancelled" }, validate: true

  has_many :shipment_boxes, -> { order(:sequence) }, dependent: :destroy, inverse_of: :order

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

  def status_label
    STATUSES[status]
  end

  # 注文をキャンセルする（状態遷移）。可否の判定は呼び出し側が行う
  def cancel!
    update!(status: :cancelled)
  end

  # 出庫済みの箱が1つでもあるか
  def any_box_shipped?
    shipment_boxes.where(status: "shipped").exists?
  end

  # 全ての箱が出庫済みか
  def all_boxes_shipped?
    shipment_boxes.where.not(status: "shipped").none?
  end

  # 配送予定日を過ぎても未出荷か（出荷済・キャンセルは遅延に含めない。
  # 配送予定日当日はまだ遅延ではない）
  def overdue?(today = Time.zone.today)
    delivery_date.present? && !shipped? && !cancelled? && delivery_date < today
  end

  # 遅延日数（配送予定日からの経過日数）
  def days_overdue(today = Time.zone.today)
    (today - delivery_date).to_i
  end

  # 遅延アラート対象の注文（配送予定日の古い＝遅延の大きい順）
  def self.overdue(today = Time.zone.today)
    where(delivery_date: ...today)
      .where.not(status: %w[shipped cancelled])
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

  # 注文一覧の絞り込み（いずれも任意、部分一致は ILIKE）
  def self.filtered(order_number: nil, product_id: nil, recipient_name: nil,
                    status: nil, delivery_from: nil, delivery_to: nil)
    scope = includes(:warehouse, order_lines: :product)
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
