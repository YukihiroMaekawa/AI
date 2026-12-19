# frozen_string_literal: true

# 棚卸しの表示用ハッシュ組み立て。状態ラベル・差異・操作可否は
# サーバー側（モデル）が持ち、フロントは表示に徹する。
class StocktakingSerializer
  def initialize(stocktaking)
    @stocktaking = stocktaking
  end

  def base
    lines = @stocktaking.stocktaking_lines
    {
      id: @stocktaking.id,
      warehouse_id: @stocktaking.warehouse_id,
      warehouse_label: @stocktaking.warehouse.label,
      status: @stocktaking.status,
      status_label: @stocktaking.status_label,
      lines_count: lines.size,
      counted_count: lines.count(&:counted?),
      difference_count: lines.count { |line| line.counted? && !line.difference.zero? },
      created_at: @stocktaking.created_at.iso8601,
      completed_at: @stocktaking.completed_at&.iso8601,
      cancelled_at: @stocktaking.cancelled_at&.iso8601,
      editable: @stocktaking.editable?,
      completable: @stocktaking.completable?,
      cancellable: @stocktaking.cancellable?
    }
  end

  def with_lines
    base.merge(lines: @stocktaking.stocktaking_lines.map { |line| line_hash(line) })
  end

  private

  def line_hash(line)
    {
      id: line.id,
      sku: line.sku,
      product_label: line.product_label,
      shelf_label: line.shelf_label,
      lot_number: line.lot_number,
      expiry_date: line.expiry_date&.iso8601,
      book_quantity: line.book_quantity,
      allocated_quantity: line.allocated_quantity,
      counted_quantity: line.counted_quantity,
      difference: line.difference,
      difference_label: line.difference_label
    }
  end
end
