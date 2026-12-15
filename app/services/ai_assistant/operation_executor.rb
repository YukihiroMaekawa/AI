# frozen_string_literal: true

# AIアシスタントが提案した業務操作の実行。
# 検証は AiAssistant::OperationValidator が担い、提案時点と実行時点の
# 両方で同じ検証を通す。ここは確認済み提案の実行だけを持つ。
class AiAssistant::OperationExecutor
  # 検証失敗の例外（正は OperationValidator。呼び出し側の rescue 用に別名を持つ）
  InvalidOperation = AiAssistant::OperationValidator::InvalidOperation

  def initialize(proposal, user: nil)
    @proposal = proposal
    @user = user
  end

  # 確認済み提案を実行する。提案行をロックして状態を再確認してから
  # 実行するため、二重実行・却下との競合で処理済みの提案の状態が
  # 「失敗」などに上書きされない（却下も同じロックを使う）。
  def call
    # 権限が無い場合は提案を失敗扱いにしない（権限が付いた後に
    # 実行できるよう、確認待ちのまま残す）
    AiAssistant::OperationValidator.authorize!(@proposal.kind, @user)

    failure_message = nil
    @proposal.with_lock do
      execute_locked
    rescue InvalidOperation, ActiveRecord::RecordInvalid => e
      # ロックの中で失敗を記録してから外で上げる（中で上げると
      # トランザクションごと巻き戻り、失敗記録が消えるため）
      @proposal.update!(status: "failed", result_message: e.message) if @proposal.pending?
      failure_message = e.message
    end
    raise InvalidOperation, failure_message if failure_message

    @proposal
  end

  private

  # 提案行ロックの中で呼ぶ。ロック取得時に再読み込みされるため、
  # pending? は最新の状態で判定できる。
  def execute_locked
    raise InvalidOperation, "この提案は既に処理されています" unless @proposal.pending?

    validated = AiAssistant::OperationValidator.call(
      kind: @proposal.kind, order_number: @proposal.order_number,
      warehouse_code: @proposal.warehouse_code, user: @user
    )
    execute(validated[:order], validated[:warehouse])
    @proposal.update!(status: "executed", executed_at: Time.current,
                      result_message: "#{@proposal.summary}を実行しました")
  end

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
