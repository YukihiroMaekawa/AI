# frozen_string_literal: true

# AIエージェントの対応案。AIは申請を作るだけで、業務操作は承認後に
# AiAgent::RequestExecutor が許可リストから実行する。
class AiAgentRequest < ApplicationRecord
  include AuditLoggable
  include HasLabels

  ACTION_TYPES = {
    "purchase_order_draft" => "発注下書き",
    "delivery_notice_draft" => "配送遅延通知下書き",
    "inquiry_reply_draft" => "問い合わせ分類・返信下書き",
    "truck_purchase_order" => "トラック購入発注",
    "stock_move_application" => "在庫移動申請"
  }.freeze
  SOURCE_TYPES = {
    "purchase_order_draft" => "ProductVariant",
    "delivery_notice_draft" => "Order",
    "inquiry_reply_draft" => "Inquiry",
    "truck_purchase_order" => "Warehouse",
    "stock_move_application" => "Stock"
  }.freeze

  STATUSES = {
    "pending" => "承認待ち",
    "approved" => "承認済み",
    "rejected" => "却下",
    "executed" => "実行済み",
    "failed" => "実行失敗"
  }.freeze

  audit_excluded_attributes %i[title body payload result_payload decision_reason result_message]

  has_label :action_type
  has_label :status

  belongs_to :decided_by, class_name: "User", optional: true
  has_one :truck_purchase_order, dependent: :restrict_with_error

  validates :action_type, inclusion: { in: ACTION_TYPES.keys }
  validates :source_type, :source_id, :detected_on, :title, :body, presence: true
  validates :source_type, inclusion: { in: SOURCE_TYPES.values }
  validates :status, inclusion: { in: STATUSES.keys }
  validates :source_id, numericality: { only_integer: true, greater_than: 0 }
  validates :decision_reason, length: { maximum: 255 }
  validate :source_type_matches_action

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  def pending?
    status == "pending"
  end

  def requester_name
    "AIエージェント"
  end

  def source_record
    {
      "ProductVariant" => ProductVariant,
      "Order" => Order,
      "Inquiry" => Inquiry,
      "Warehouse" => Warehouse,
      "Stock" => Stock
    }.fetch(source_type).find_by(id: source_id)
  rescue KeyError
    nil
  end

  private

  def source_type_matches_action
    return if SOURCE_TYPES[action_type] == source_type

    errors.add(:source_type, "が対応案の種類と一致しません")
  end
end
