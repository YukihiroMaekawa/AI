# frozen_string_literal: true

# 在庫移動台帳1行の表示用ハッシュ組み立て。ラベル・増減表示は
# サーバー側（モデル）が持ち、フロントは表示に徹する。
class StockMovementSerializer
  def initialize(movement)
    @movement = movement
  end

  def base
    {
      id: @movement.id,
      created_at: @movement.created_at.iso8601,
      kind_label: @movement.kind_label,
      sku: @movement.sku,
      product_label: @movement.product_label,
      shelf_label: @movement.shelf_label,
      lot_number: @movement.lot_number,
      expiry_date: @movement.expiry_date&.iso8601,
      quantity_delta: @movement.quantity_delta,
      quantity_delta_label: @movement.quantity_delta_label,
      quantity_after: @movement.quantity_after,
      reference_label: @movement.reference_label
    }
  end
end
