# frozen_string_literal: true

# 検品の照合と検品記録を行う。検品は箱（伝票）単位で、2つのQRを続けて読み取る:
#   1. 伝票QR: Allocation#qr_payload と対になる
#        CHK1:注文番号:商品コード:ロケーションコード:棚コード:引当ID
#   2. 棚QR: Shelf#qr_payload と対になる
#        SHELF1:倉庫コード:ロケーションコード:棚コード
# 伝票QRの引当が置かれている棚と、読み取った棚QRの棚が一致したら検品済みにする。
#
# 戻り値は { result: "ok" | "ng", message: String } のハッシュで、
# 成功時のみ allocation_id を含む。
class InspectionVerifier
  def initialize(box)
    @box = box
    @order = box.order
  end

  # 伝票QRの読み取り値から対象の引当を特定する（検品ステップ1の対象表示用）。
  # ペイロード形式の知識はここ（バックエンド）だけが持ち、フロントは生の値を送る。
  # 検品記録はしない。成功時は { result: "ok", allocation_id: }、
  # 失敗時は verify と同じエラーハッシュを返す。
  def lookup(slip_code)
    allocation_or_error = find_allocation(slip_code)
    return allocation_or_error if allocation_or_error.is_a?(Hash)

    { result: "ok", allocation_id: allocation_or_error.id }
  end

  def verify(slip_code, shelf_code)
    allocation_or_error = find_allocation(slip_code)
    return allocation_or_error if allocation_or_error.is_a?(Hash)

    allocation = allocation_or_error

    shelf_or_error = find_shelf(shelf_code)
    return shelf_or_error if shelf_or_error.is_a?(Hash)

    shelf = shelf_or_error
    if shelf.id != allocation.stock.shelf_id
      return { result: "ng", message: "棚が一致しません" }
    end

    allocation.update!(inspected_at: Time.current) if allocation.inspected_at.nil?
    stock = allocation.stock
    { result: "ok",
      message: "検品OK: #{stock.product.code} / #{stock.shelf.location.code} 棚#{stock.shelf.code}",
      allocation_id: allocation.id }
  end

  private

  # 伝票QRを検証し、対象の引当を返す。失敗時はエラーハッシュを返す。
  def find_allocation(code)
    parts = code.to_s.strip.split(":")
    unless parts.size == 6 && parts[0] == "CHK1"
      return { result: "ng", message: "伝票QRコードの形式が正しくありません" }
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

    allocation
  end

  # 棚QRを検証し、対象の棚を返す。失敗時はエラーハッシュを返す。
  def find_shelf(code)
    parts = code.to_s.strip.split(":")
    unless parts.size == 4 && parts[0] == "SHELF1"
      return { result: "ng", message: "棚QRコードの形式が正しくありません" }
    end

    _tag, warehouse_code, location_code, shelf_code = parts

    warehouse = Warehouse.find_by(code: warehouse_code)
    location = warehouse&.locations&.find_by(code: location_code)
    shelf = location&.shelves&.find_by(code: shelf_code)
    return { result: "ng", message: "棚が見つかりません" } if shelf.nil?

    shelf
  end
end
