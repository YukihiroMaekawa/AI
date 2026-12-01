# frozen_string_literal: true

# 入庫予定（ヘッダー）。仕入先・入庫先倉庫・入庫予定日と、明細
# （商品×予定数量）を持つ。ステータスは「予定」「入庫済」の2つだけ。
# 入庫確定・入庫取消は業務処理（後続実装）でステータスを遷移させる。
class InboundSchedule < ApplicationRecord
  include LabeledOptions
  include NormalizesLines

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
  validate :must_have_lines
  validate :not_editable_when_received, on: :update

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_not_received, prepend: true

  def status_label
    STATUSES[status]
  end

  def self.status_options
    hash_options(STATUSES)
  end

  # 編集・削除ができるか（「予定」のものだけ）。
  # 画面のボタン表示もこの判定（シリアライザ経由）を使う
  def editable?
    pending?
  end

  # 明細パラメータ（正規化済みの [{ product_id:, quantity: }, ...]）から
  # 明細を組み立てる（保存はしない）
  def build_lines(lines)
    lines.each { |line| inbound_schedule_lines.build(line) }
  end

  # ヘッダーと明細をまとめて更新する（明細は全て作り直す）。
  # 検証エラー時は ActiveRecord::RecordInvalid を raise する
  def update_with_lines(attributes, lines)
    transaction do
      assign_attributes(attributes)
      inbound_schedule_lines.destroy_all
      build_lines(lines)
      save!
    end
  end

  # 入庫予定明細の合計個数
  def total_quantity
    inbound_schedule_lines.sum(&:quantity)
  end

  # 入庫予定一覧の絞り込み（いずれも任意、部分一致は ILIKE）
  def self.filtered(schedule_number: nil, supplier_id: nil, warehouse_id: nil,
                    product_id: nil, status: nil, scheduled_from: nil, scheduled_to: nil)
    scope = includes(:supplier, :warehouse, inbound_schedule_lines: :product)
    scope = scope.where("inbound_schedules.schedule_number ILIKE ?", "%#{schedule_number}%") if schedule_number.present?
    scope = scope.where(supplier_id: supplier_id) if supplier_id.present?
    scope = scope.where(warehouse_id: warehouse_id) if warehouse_id.present?
    if product_id.present?
      scope = scope.joins(:inbound_schedule_lines).where(inbound_schedule_lines: { product_id: product_id }).distinct
    end
    scope = scope.where(status: status) if status.present?
    scope = scope.where(scheduled_date: scheduled_from..) if scheduled_from.present?
    scope = scope.where(scheduled_date: ..scheduled_to) if scheduled_to.present?
    scope
  end

  private

  def must_have_lines
    errors.add(:inbound_schedule_lines, "を1件以上入力してください") if inbound_schedule_lines.empty?
  end

  # 入庫済みのものは内容を変更できない（ステータス遷移は除く）。
  # 変更したい場合は先に入庫を取り消す（入庫取消は後続実装）。
  def not_editable_when_received
    return unless status_was == "received" && status == status_was

    header_changed = (changes.keys - %w[updated_at]).any?
    lines_changed = inbound_schedule_lines.any? { |line| line.new_record? || line.marked_for_destruction? }
    return unless header_changed || lines_changed

    errors.add(:base, "入庫済みの入庫予定は変更できません。先に入庫を取り消してください")
  end

  def ensure_not_received
    return unless received?

    errors.add(:base, "入庫済みの入庫予定は削除できません")
    throw(:abort)
  end
end
