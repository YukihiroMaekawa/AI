# frozen_string_literal: true

# 在庫移動台帳への記録の単一入口。在庫数量を変更した直後に、
# 同じトランザクションの中で呼ぶこと（呼び出し側がトランザクションを
# 張る。在庫変更だけが確定して台帳が欠ける、またはその逆を防ぐ）。
# SKU・商品表示名・棚ラベル・ロット番号は記録時点の値を写し取る。
# 増減が0の場合は台帳に残さない（数量が変わっていないため）。
class Inventory::StockMovementRecorder
  # quantity_after は変更後の在庫数。省略時は stock の現在値を使う
  # （在庫行の削除では削除前の値が残るため、呼び出し側が0を渡す）
  def self.call(stock:, kind:, quantity_delta:, reference_label: nil, quantity_after: nil)
    return if quantity_delta.to_i.zero?

    variant = stock.product_variant
    StockMovement.create!(
      product_variant: variant,
      shelf: stock.shelf,
      sku: variant.sku,
      product_label: variant.sku_label,
      shelf_label: stock.shelf.full_label,
      lot_number: stock.lot_number,
      expiry_date: stock.expiry_date,
      kind: kind,
      quantity_delta: quantity_delta.to_i,
      quantity_after: quantity_after.nil? ? stock.quantity : quantity_after,
      reference_label: reference_label
    )
  end
end
