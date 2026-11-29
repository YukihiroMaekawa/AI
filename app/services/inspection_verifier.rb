# frozen_string_literal: true

# 検品コード（QRコードまたは手入力）の照合と検品記録を行う。検品は箱（伝票）単位。
#
# ペイロード形式は Allocation#qr_payload と対になる:
#   CHK1:注文番号:商品コード:ロケーションコード:棚コード:引当ID
#
# 戻り値は { result: "ok" | "ng", message: String } のハッシュで、
# 成功時のみ allocation_id を含む。
class InspectionVerifier
  def initialize(box)
    @box = box
    @order = box.order
  end

  def verify(code)
    parts = code.to_s.strip.split(":")
    unless parts.size == 6 && parts[0] == "CHK1"
      return { result: "ng", message: "QRコードの形式が正しくありません" }
    end

    _tag, order_number, product_code, location_code, shelf_code, allocation_id = parts

    if order_number != @order.order_number
      return { result: "ng", message: "別の注文のQRコードです" }
    end

    allocation = @box.allocations.find_by(id: allocation_id)
    if allocation.nil?
      return { result: "ng", message: "この伝票の引当明細にないQRコードです" }
    end

    stock = allocation.stock
    if stock.product.code != product_code ||
       stock.shelf.location.code != location_code ||
       stock.shelf.code != shelf_code
      return { result: "ng", message: "ロケーション・棚または商品が一致しません" }
    end

    allocation.update!(inspected_at: Time.current) if allocation.inspected_at.nil?
    { result: "ok", message: "検品OK: #{product_code} / #{location_code} 棚#{shelf_code}", allocation_id: allocation.id }
  end
end
