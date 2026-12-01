# frozen_string_literal: true

class Order < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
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
  validate :must_have_lines
  validates :recipient_name, presence: true
  validates :recipient_address, presence: true
  validates :delivery_date, presence: true
  validate :not_editable_while_allocated, on: :update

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

  # 画面フォームの明細パラメータ（生の [{ product_id:, quantity: }, ...]）を
  # 正規化する。空行（商品未選択）は除外し、同じ商品は数量を合算する
  def self.normalize_lines(raw_lines)
    merged = {}
    raw_lines.each do |line|
      product_id = line[:product_id].to_i
      next if product_id <= 0

      merged[product_id] = (merged[product_id] || 0) + line[:quantity].to_i
    end
    merged.map { |product_id, quantity| { product_id: product_id, quantity: quantity } }
  end

  # 明細パラメータ（正規化済みの [{ product_id:, quantity: }, ...]）から
  # 明細を組み立てる（保存はしない）
  def build_lines(lines)
    lines.each { |line| order_lines.build(line) }
  end

  # ヘッダーと明細をまとめて更新する（明細は全て作り直す）。
  # 検証エラー時は ActiveRecord::RecordInvalid を raise する
  def update_with_lines(attributes, lines)
    transaction do
      assign_attributes(attributes)
      order_lines.destroy_all
      build_lines(lines)
      save!
      # Webhook の order.updated 判定用（明細だけの変更でも発火させる）。
      # ヘッダーに変更がなければ after_commit が発火しないため touch で保証する
      @webhook_lines_replaced = true
      touch if saved_changes.except("updated_at").empty?
    end
  end

  def self.status_options
    hash_options(STATUSES)
  end

  # 注文明細の合計個数
  def total_quantity
    order_lines.sum(&:quantity)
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

  def must_have_lines
    errors.add(:order_lines, "を1件以上入力してください") if order_lines.empty?
  end

  # 引当済み・箱割り済の間は内容を変更できない（ステータス遷移は除く）。
  # 変更したい場合は先に引当を取り消す。
  def not_editable_while_allocated
    return unless %w[allocated packed].include?(status_was) && status == status_was

    header_changed = (changes.keys - %w[updated_at]).any?
    lines_changed = order_lines.any? { |line| line.new_record? || line.marked_for_destruction? }
    return unless header_changed || lines_changed

    errors.add(:base, "引当済みの注文は変更できません。先に引当を取り消してください")
  end
end
