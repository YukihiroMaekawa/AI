# frozen_string_literal: true

# AIアシスタントが提案した業務操作の検証と実行。
# 提案時点（ProposeOperation ツール）と実行時点（ユーザーの確認後）の
# 両方で同じ検証を通し、状態が変わっていたら実行しない。
# 認証がまだ無いため対象は取り消し可能な操作だけに絞る
# （削除・出庫・注文キャンセルは提案も実行もできない）。
class AiAssistant::OperationExecutor
  class InvalidOperation < StandardError; end

  # 提案できる操作と、実行可能な注文ステータス
  REQUIRED_STATUS = {
    "allocate_order" => %w[pending],
    "release_allocation" => %w[allocated],
    "pack_order" => %w[allocated],
    "unpack_order" => %w[packed]
  }.freeze

  # 提案内容を検証し、確認ダイアログに出す要約文を返す。
  # 実行できない場合は InvalidOperation を上げる。
  def self.validate!(kind:, order_number:, warehouse_code: nil)
    order = find_order!(kind, order_number)
    warehouse = find_warehouse!(kind, warehouse_code)
    summary = summary_for(kind, order, warehouse)
    { order: order, warehouse: warehouse, summary: summary }
  end

  def initialize(proposal)
    @proposal = proposal
  end

  # 確認済み提案を実行する。二重実行は status の遷移で防ぐ。
  def call
    raise InvalidOperation, "この提案は既に処理されています" unless @proposal.pending?

    validated = self.class.validate!(
      kind: @proposal.kind, order_number: @proposal.order_number,
      warehouse_code: @proposal.warehouse_code
    )
    execute(validated[:order], validated[:warehouse])
    @proposal.update!(status: "executed", executed_at: Time.current,
                      result_message: "#{@proposal.summary}を実行しました")
    @proposal
  rescue InvalidOperation, ActiveRecord::RecordInvalid => e
    @proposal.update!(status: "failed", result_message: e.message) if @proposal.pending?
    raise InvalidOperation, e.message
  end

  def self.find_order!(kind, order_number)
    unless REQUIRED_STATUS.key?(kind)
      raise InvalidOperation, "提案できない操作です: #{kind}（削除・出庫などは対象外です）"
    end

    order = Order.find_by(order_number: order_number.to_s.strip)
    raise InvalidOperation, "注文が見つかりません: #{order_number}" unless order
    unless REQUIRED_STATUS[kind].include?(order.status)
      raise InvalidOperation,
            "注文 #{order.order_number} は#{order.status_label}のため" \
            "#{AiOperationProposal::KINDS[kind]}できません"
    end

    order
  end
  private_class_method :find_order!

  def self.find_warehouse!(kind, warehouse_code)
    return nil unless kind == "allocate_order"

    code = warehouse_code.to_s.strip
    warehouse = code.present? ? Warehouse.find_by(code: code) : sole_warehouse
    raise InvalidOperation, "引当先の倉庫を指定してください" unless warehouse

    warehouse
  end
  private_class_method :find_warehouse!

  def self.sole_warehouse
    warehouses = Warehouse.limit(2).to_a
    warehouses.one? ? warehouses.first : nil
  end
  private_class_method :sole_warehouse

  def self.summary_for(kind, order, warehouse)
    base = "注文 #{order.order_number}（#{order.status_label}）: " \
           "#{AiOperationProposal::KINDS[kind]}"
    kind == "allocate_order" ? "#{base}（倉庫: #{warehouse.code}）" : base
  end
  private_class_method :summary_for

  private

  def execute(order, warehouse)
    case @proposal.kind
    when "allocate_order"
      Orders::OrderAllocator::Allocate.new(order, warehouse: warehouse).call
    when "release_allocation"
      Orders::OrderAllocator::Release.new(order).call
    when "pack_order"
      Shipping::BoxPacker.new(order).call
    when "unpack_order"
      Shipping::BoxUnpacker.new(order).call
    end
  rescue Orders::OrderAllocator::InsufficientStock,
         Orders::OrderAllocator::InvalidStatus,
         Orders::OrderAllocator::WarehouseRequired,
         Shipping::BoxPacker::InvalidStatus,
         Shipping::BoxPacker::AlreadyShipped => e
    raise InvalidOperation, e.message
  end
end
