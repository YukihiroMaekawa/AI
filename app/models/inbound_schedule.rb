# frozen_string_literal: true

# 入庫予定（ヘッダー）。仕入先・入庫先倉庫・入庫予定日と、明細
# （商品×予定数量）を持つ。ステータスは「予定」「入庫済」の2つだけ。
# 入庫確定・入庫取消は業務処理（Inbound::InboundReceiver）でステータスを遷移させる。
class InboundSchedule < ApplicationRecord
  include LabeledOptions
  include NormalizesLines
  include HasLines
  include WebhookNotifiable
  include AuditLoggable
  include HasLabels

  has_label :status

  # HasLines の差分宣言（明細の関連名と、変更を禁止するステータス・文言）
  self.lines_association = :inbound_schedule_lines
  self.locked_statuses = %w[received]
  self.locked_message = "入庫済みの入庫予定は変更できません。先に入庫を取り消してください"

  belongs_to :supplier
  belongs_to :warehouse
  has_many :inbound_schedule_lines, -> { order(:id) }, dependent: :destroy,
           inverse_of: :inbound_schedule

  STATUSES = {
    "pending" => "予定",
    "received" => "入庫済"
  }.freeze

  enum :status, { pending: "pending", received: "received" }, validate: true

  validates :schedule_number, presence: true, uniqueness: true
  validates :scheduled_date, presence: true

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_not_received, prepend: true

  def self.status_options
    hash_options(STATUSES)
  end

  # 編集・削除ができるか（「予定」のものだけ）。
  # 画面のボタン表示もこの判定（シリアライザ経由）を使う
  def editable?
    pending?
  end

  # 入庫予定日を過ぎても未入庫か（入庫予定日当日はまだ遅延ではない）
  def overdue?(today = Time.zone.today)
    scheduled_date.present? && pending? && scheduled_date < today
  end

  # 遅延日数（入庫予定日からの経過日数）
  def days_overdue(today = Time.zone.today)
    (today - scheduled_date).to_i
  end

  # 遅延アラート対象の入庫予定（入庫予定日の古い＝遅延の大きい順）
  def self.overdue(today = Time.zone.today)
    pending.where(scheduled_date: ...today).order(:scheduled_date, :schedule_number)
  end

  # 一覧・CSVエクスポート共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[schedule_number supplier_id warehouse_id product_variant_id status scheduled_from scheduled_to].freeze

  # 入庫予定一覧の絞り込み（いずれも任意、部分一致は ILIKE）
  def self.filtered(schedule_number: nil, supplier_id: nil, warehouse_id: nil,
                    product_variant_id: nil, status: nil, scheduled_from: nil, scheduled_to: nil)
    scope = includes(:supplier, :warehouse, inbound_schedule_lines: { product_variant: :product })
    scope = scope.where("inbound_schedules.schedule_number ILIKE ?", "%#{schedule_number}%") if schedule_number.present?
    scope = scope.where(supplier_id: supplier_id) if supplier_id.present?
    scope = scope.where(warehouse_id: warehouse_id) if warehouse_id.present?
    if product_variant_id.present?
      scope = scope.joins(:inbound_schedule_lines).where(inbound_schedule_lines: { product_variant_id: product_variant_id }).distinct
    end
    scope = scope.where(status: status) if status.present?
    scope = scope.where(scheduled_date: scheduled_from..) if scheduled_from.present?
    scope = scope.where(scheduled_date: ..scheduled_to) if scheduled_to.present?
    scope
  end

  private

  # 明細差し替え後のフック（HasLines）。明細だけの変更でも Webhook の
  # inbound_schedule.updated を発火させるため、判定用フラグを立て、ヘッダーに
  # 変更がなければ after_commit が発火しないので touch で保証する（注文と同じ）
  def after_lines_replaced
    @webhook_lines_replaced = true
    touch if saved_changes.except("updated_at").empty?
  end

  # Webhook の更新イベントの振り分け（WebhookNotifiable のオーバーライド）。
  # - ヘッダー（ステータスを除く）または明細が変わったら inbound_schedule.updated
  # - ステータス遷移だけの更新は業務イベント（入庫確定・入庫取消）側で
  #   通知するため発火しない
  def webhook_update_event
    # フラグは1回の保存に対するものなので、判定したらクリアする
    lines_replaced = @webhook_lines_replaced
    @webhook_lines_replaced = false
    if lines_replaced || (saved_changes.keys - %w[status updated_at]).any?
      "inbound_schedule.updated"
    end
  end

  def ensure_not_received
    return unless received?

    errors.add(:base, "入庫済みの入庫予定は削除できません")
    throw(:abort)
  end
end
