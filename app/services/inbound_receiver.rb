# frozen_string_literal: true

# 入庫確定・入庫取消。入庫予定（ヘッダー）単位で全明細を一括処理する
# （部分入庫はしない）。
#
# 確定: 明細ごとに指定された棚の在庫へ予定数量を加算し、明細に棚と
# 確定日時を記録して、ステータスを「入庫済」にする。
# 取消: 入庫した棚の在庫から入庫分を差し引いて、明細の記録をクリアし、
# ステータスを「予定」に戻す。入庫分が引当などで使われている明細が
# 1つでもあれば取り消せない。
#
# どちらも全明細を1つのトランザクションで囲み、途中で失敗したら
# 全て巻き戻す。在庫の更新は行ロックを取ってから行う（引当・出庫と同じ流儀）。
class InboundReceiver
  class InvalidStatus < StandardError; end
  class ShelfNotSpecified < StandardError; end
  class ShelfOutOfWarehouse < StandardError; end

  # 取り消せない明細がある場合に raise する。reasons に明細ごとの理由を持つ
  class CancellationBlocked < StandardError
    attr_reader :reasons

    def initialize(reasons)
      @reasons = reasons
      super(reasons.join("／"))
    end
  end

  def initialize(schedule)
    @schedule = schedule
  end

  # 入庫確定。shelf_ids は { 明細ID => 棚ID }（キーは文字列でもよい）。
  # 棚は入庫予定の倉庫配下のものだけを受け付ける
  def receive!(shelf_ids)
    raise InvalidStatus, "予定の入庫予定のみ入庫確定できます" unless @schedule.pending?

    InboundSchedule.transaction do
      assignments = @schedule.inbound_schedule_lines.map do |line|
        [ line, resolve_shelf!(line, shelf_ids) ]
      end
      received_at = Time.current
      # ロック順をそろえるため棚ID順に処理する
      assignments.sort_by { |line, shelf| [ shelf.id, line.id ] }.each do |line, shelf|
        add_to_stock!(line, shelf)
        line.update!(shelf: shelf, received_at: received_at)
      end
      @schedule.update!(status: "received")
    end
    WebhookDispatcher.dispatch_event("inbound_schedule.received", @schedule)
    @schedule
  end

  # 入庫取消。全明細の取消条件を先に確認し、1つでも満たさなければ
  # 何も差し引かずに CancellationBlocked を raise する
  def cancel!
    raise InvalidStatus, "入庫済みの入庫予定のみ取り消せます" unless @schedule.received?

    InboundSchedule.transaction do
      lines = @schedule.inbound_schedule_lines.to_a
      stocks = received_stocks(lines)
      ensure_cancellable!(lines, stocks)
      lines.each do |line|
        stocks[line.id].update!(quantity: stocks[line.id].quantity - line.quantity)
        line.update!(shelf: nil, received_at: nil)
      end
      @schedule.update!(status: "pending")
    end
    WebhookDispatcher.dispatch_event("inbound_schedule.receiving_cancelled", @schedule)
    @schedule
  end

  private

  # 明細に指定された棚を解決する。未指定・存在しない棚・別倉庫の棚はエラー
  def resolve_shelf!(line, shelf_ids)
    shelf_id = shelf_ids[line.id] || shelf_ids[line.id.to_s]
    if shelf_id.blank?
      raise ShelfNotSpecified, "入庫先の棚が指定されていません（#{line.product.label}）"
    end

    shelf = Shelf.find_by(id: shelf_id)
    if shelf.nil? || shelf.location.warehouse_id != @schedule.warehouse_id
      raise ShelfOutOfWarehouse,
            "入庫先の棚は入庫予定の倉庫（#{@schedule.warehouse.label}）配下から選んでください（#{line.product.label}）"
    end
    shelf
  end

  # 棚の在庫へ予定数量を加算する。在庫レコードが無ければ作り、
  # ある場合は行ロックを取ってから加算する
  def add_to_stock!(line, shelf)
    stock = Stock.find_by(product_id: line.product_id, shelf_id: shelf.id)
    if stock
      stock.lock!
      stock.update!(quantity: stock.quantity + line.quantity)
    else
      Stock.create!(product: line.product, shelf: shelf, quantity: line.quantity)
    end
  end

  # 取消対象の在庫を { 明細ID => Stock } で返す（無い明細は nil）。
  # 在庫行は id 順に行ロックし、ロック時に最新値を読み直す
  def received_stocks(lines)
    pairs = lines.map do |line|
      stock = line.shelf_id ? Stock.find_by(product_id: line.product_id, shelf_id: line.shelf_id) : nil
      [ line, stock ]
    end
    pairs.sort_by { |_, stock| stock&.id || 0 }.each { |_, stock| stock&.lock! }
    pairs.to_h { |line, stock| [ line.id, stock ] }
  end

  # 全明細の取消条件（在庫数 − 引当済み数 が入庫数量以上）を確認する
  def ensure_cancellable!(lines, stocks)
    reasons = lines.filter_map do |line|
      stock = stocks[line.id]
      if line.shelf.nil?
        "#{line.product.label}: 入庫先の棚が記録されていないため取り消せません"
      elsif stock.nil?
        "#{line.product.label}（#{line.shelf.full_label}）: 在庫が存在しないため取り消せません"
      elsif stock.available_quantity < line.quantity
        "#{line.product.label}（#{line.shelf.full_label}）: " \
          "在庫数#{stock.quantity} − 引当済み数#{stock.allocated_quantity} = #{stock.available_quantity} のため、" \
          "入庫分#{line.quantity}を取り消せません"
      end
    end
    raise CancellationBlocked, reasons if reasons.any?
  end
end
