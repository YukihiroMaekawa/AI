# frozen_string_literal: true

# 棚卸しの確定。差異（実数−開始時点の帳簿数）を現在の在庫数へ
# 同一トランザクションで反映し、在庫移動台帳にも「棚卸し」として
# 記録する。実数で上書きしないのは、棚卸し中に起きた入出庫を
# 消さないため。
#
# 引当との関係: 反映後の在庫数が引当済み数を下回る場合は確定できない
# （在庫編集と同じルール。廃棄だけが例外）。引当を取り消すか、
# 実数を数え直してから確定する。反映後の在庫数が0未満になる場合も
# 同様に確定できない。1明細でも止まる場合は全体を巻き戻す。
class Inventory::Stocktaking::Complete
  def self.call(stocktaking:)
    Stocktaking.transaction do
      stocktaking.lock!
      ensure_completable!(stocktaking)
      apply_differences!(stocktaking)
      stocktaking.update!(status: :completed, completed_at: Time.current)
    end
    stocktaking
  end

  def self.ensure_completable!(stocktaking)
    return ensure_all_counted!(stocktaking) if stocktaking.counting?

    raise Inventory::Stocktaking::InvalidOperation,
          "棚卸し中の棚卸しだけ確定できます"
  end
  private_class_method :ensure_completable!

  def self.ensure_all_counted!(stocktaking)
    return if stocktaking.stocktaking_lines.all?(&:counted?)

    raise Inventory::Stocktaking::InvalidOperation,
          "実数が未入力の明細があります。全て入力してから確定してください"
  end
  private_class_method :ensure_all_counted!

  # 差異のある明細だけを在庫へ反映する。検証を全明細分先に済ませてから
  # 反映するので、途中で止まっても部分反映は起きない
  def self.apply_differences!(stocktaking)
    targets = stocktaking.stocktaking_lines.reject { |line| line.difference.zero? }
    stocks = lock_stocks(targets)
    targets.each { |line| ensure_applicable!(stocktaking, line, stocks[line.stock_id]) }
    targets.each { |line| apply_difference!(stocktaking, line, stocks[line.stock_id]) }
  end
  private_class_method :apply_differences!

  # 在庫行を id 順にロックする（引当・出庫と同じロック順序の流儀）
  def self.lock_stocks(lines)
    stock_ids = lines.filter_map(&:stock_id).uniq.sort
    Stock.where(id: stock_ids).order(:id).lock.index_by(&:id)
  end
  private_class_method :lock_stocks

  def self.ensure_applicable!(stocktaking, line, stock)
    raise_missing_stock!(line) unless stock
    raise_moved_stock!(line) unless stock.warehouse.id == stocktaking.warehouse_id

    target_quantity = stock.quantity + line.difference
    raise_below_zero!(line, stock) if target_quantity.negative?
    return if target_quantity >= stock.allocated_quantity

    raise Inventory::Stocktaking::InvalidOperation,
          "反映後の在庫数（#{target_quantity}）が引当済み数" \
          "（#{stock.allocated_quantity}）を下回るため確定できません" \
          "（#{line.product_label} / #{line.shelf_label}）。" \
          "引当を取り消すか、実数を数え直してください"
  end
  private_class_method :ensure_applicable!

  def self.raise_missing_stock!(line)
    raise Inventory::Stocktaking::InvalidOperation,
          "在庫行が削除されているため確定できません" \
          "（#{line.product_label} / #{line.shelf_label}）。棚卸しを取り消して開始し直してください"
  end
  private_class_method :raise_missing_stock!

  def self.raise_moved_stock!(line)
    raise Inventory::Stocktaking::InvalidOperation,
          "在庫が対象倉庫から移動しているため確定できません" \
          "（#{line.product_label} / #{line.shelf_label}）。棚卸しを取り消して開始し直してください"
  end
  private_class_method :raise_moved_stock!

  def self.raise_below_zero!(line, stock)
    raise Inventory::Stocktaking::InvalidOperation,
          "棚卸し中に在庫が減っているため、差異を反映すると在庫数が0未満になります" \
          "（#{line.product_label} / #{line.shelf_label}、現在の在庫数 #{stock.quantity}）。" \
          "棚卸しを取り消して開始し直してください"
  end
  private_class_method :raise_below_zero!

  def self.apply_difference!(stocktaking, line, stock)
    stock.update!(quantity: stock.quantity + line.difference)
    Inventory::StockMovementRecorder.call(
      stock: stock, kind: "stocktaking", quantity_delta: line.difference,
      reference_label: "棚卸し ##{stocktaking.id}"
    )
  end
  private_class_method :apply_difference!
end
