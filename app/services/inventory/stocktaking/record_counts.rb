# frozen_string_literal: true

# 棚卸しの実数入力。棚卸し中の明細へ実数を保存するだけで、
# 在庫には触らない。空欄は未入力に戻す。
# counts は { 明細ID => 実数（整数・整数文字列・空欄） }。
class Inventory::Stocktaking::RecordCounts
  def self.call(stocktaking:, counts:)
    ensure_counting!(stocktaking)
    lines = stocktaking.stocktaking_lines.index_by(&:id)
    normalized = normalize_counts!(counts, lines)

    Stocktaking.transaction do
      stocktaking.lock!
      ensure_counting!(stocktaking)
      normalized.each { |line, quantity| line.update!(counted_quantity: quantity) }
    end
    stocktaking
  end

  def self.ensure_counting!(stocktaking)
    return if stocktaking.counting?

    raise Inventory::Stocktaking::InvalidOperation,
          "棚卸し中の棚卸しだけ実数を入力できます"
  end
  private_class_method :ensure_counting!

  # 明細IDと実数を検証して [明細, 実数] の配列にする。
  # 対象外の明細IDや不正な実数が1つでもあれば全体を止める
  def self.normalize_counts!(counts, lines)
    counts.map do |line_id, raw_quantity|
      line = lines[line_id.to_i]
      raise Inventory::Stocktaking::InvalidOperation, "対象外の明細が含まれています" unless line

      [ line, normalize_quantity!(raw_quantity, line) ]
    end
  end
  private_class_method :normalize_counts!

  def self.normalize_quantity!(raw_quantity, line)
    return nil if raw_quantity.blank?

    quantity = Integer(raw_quantity, exception: false)
    return quantity if quantity && quantity >= 0

    raise Inventory::Stocktaking::InvalidOperation,
          "実数は0以上の整数で入力してください（#{line.product_label} / #{line.shelf_label}）"
  end
  private_class_method :normalize_quantity!
end
