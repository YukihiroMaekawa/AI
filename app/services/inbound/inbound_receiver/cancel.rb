# frozen_string_literal: true

# 入庫取消。入庫した棚・ロットの在庫から入庫分を差し引いて、
# 明細の記録をクリアし、ステータスを「予定」に戻す。
# 入庫分が引当などで使われている明細が1つでもあれば取り消せない。
# 全明細を1つのトランザクションで囲み、途中で失敗したら全て巻き戻す。
# 在庫の更新は行ロックを取ってから行う（引当・出庫と同じ流儀）。
class Inbound::InboundReceiver
  class Cancel
    def initialize(schedule)
      @schedule = schedule
    end

    # 全明細の取消条件を先に確認し、1つでも満たさなければ
    # 何も差し引かずに CancellationBlocked を raise する
    def call
      InboundSchedule.transaction do
        # 状態確認は入庫予定行をロックしてから行う（同時取消の二重実行防止）。
        # 明細もロック後に読み直し、最新の記録で判定する
        @schedule.lock!
        raise InvalidStatus, "入庫済みの入庫予定のみ取り消せます" unless @schedule.received?

        lines = @schedule.inbound_schedule_lines.reload.to_a
        stocks = received_stocks(lines)
        ensure_cancellable!(lines, stocks)
        lines.each do |line|
          stocks[line.id].update!(quantity: stocks[line.id].quantity - line.quantity)
          Inventory::StockMovementRecorder.call(
            stock: stocks[line.id], kind: "inbound_cancellation",
            quantity_delta: -line.quantity,
            reference_label: "入庫予定 #{@schedule.schedule_number}"
          )
          line.update!(shelf: nil, received_at: nil, expiry_date: nil)
        end
        @schedule.update!(status: "pending")
        Webhooks::Dispatcher.dispatch_event("inbound_schedule.receiving_cancelled", @schedule)
      end
      @schedule
    end

    private

    # 取消対象の在庫を { 明細ID => Stock } で返す（無い明細は nil）。
    # 在庫行は id 順に行ロックし、ロック時に最新値を読み直す
    def received_stocks(lines)
      pairs = lines.map do |line|
        stock = if line.shelf_id
                  Stock.lot_for(product_variant_id: line.product_variant_id, shelf_id: line.shelf_id,
                                expiry_date: line.expiry_date)
        end
        [ line, stock ]
      end
      pairs.sort_by { |_, stock| stock&.id || 0 }.each { |_, stock| stock&.lock! }
      pairs.to_h { |line, stock| [ line.id, stock ] }
    end

    # 全明細の取消条件（在庫数 − 引当済み数 が入庫数量以上）を確認する
    def ensure_cancellable!(lines, stocks)
      reasons = lines.filter_map { |line| cancellation_blocker(line, stocks[line.id]) }
      raise CancellationBlocked, reasons if reasons.any?
    end

    # 明細1件分の取消不可理由（取り消せる場合は nil）
    def cancellation_blocker(line, stock)
      return "#{line.product_variant.sku_label}: 入庫先の棚が記録されていないため取り消せません" if line.shelf.nil?
      if stock.nil?
        return "#{line.product_variant.sku_label}（#{line.shelf.full_label}）: 在庫が存在しないため取り消せません"
      end
      return unless stock.available_quantity < line.quantity

      "#{line.product_variant.sku_label}（#{line.shelf.full_label}）: " \
        "在庫数#{stock.quantity} − 引当済み数#{stock.allocated_quantity} = #{stock.available_quantity} のため、" \
        "入庫分#{line.quantity}を取り消せません"
    end
  end
end
