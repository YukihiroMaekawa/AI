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
# 内部の検証失敗は VerificationError で表し、公開メソッドがエラーハッシュに変換する。
class InspectionVerifier
  # QRの検証失敗（形式不正・対象が見つからない等）。message がそのまま画面に出る。
  class VerificationError < StandardError; end

  def initialize(box)
    @box = box
    @order = box.order
  end

  # 伝票QRの読み取り値から対象の引当を特定する（検品ステップ1の対象表示用）。
  # ペイロード形式の知識はここ（バックエンド）だけが持ち、フロントは生の値を送る。
  # 検品記録はしない。成功時は { result: "ok", allocation_id: }、
  # 失敗時は verify と同じエラーハッシュを返す。
  def lookup(slip_code)
    allocation = find_allocation(slip_code)
    { result: "ok", allocation_id: allocation.id }
  rescue VerificationError => e
    { result: "ng", message: e.message }
  end

  def verify(slip_code, shelf_code)
    allocation = find_allocation(slip_code)
    shelf = find_shelf(shelf_code)

    if shelf.id != allocation.stock.shelf_id
      return { result: "ng", message: "棚が一致しません" }
    end

    if allocation.inspected_at.nil?
      allocation.update!(inspected_at: Time.current)
      WebhookDispatcher.dispatch(
        event: "inspection.completed",
        data: WebhookPayload.data_for("inspection.completed", allocation),
        subject_label: WebhookPayload.subject_label(allocation)
      )
    end
    stock = allocation.stock
    { result: "ok",
      message: "検品OK: #{stock.product.code} / #{stock.shelf.location.code} 棚#{stock.shelf.code}",
      allocation_id: allocation.id }
  rescue VerificationError => e
    { result: "ng", message: e.message }
  end

  private

  # 伝票QRを検証し、対象の引当を返す。失敗時は VerificationError を raise する。
  def find_allocation(code)
    parts = code.to_s.strip.split(":")
    unless parts.size == 6 && parts[0] == Allocation::QR_PREFIX
      raise VerificationError, "伝票QRコードの形式が正しくありません"
    end

    _tag, order_number, product_code, location_code, shelf_code, allocation_id = parts

    if order_number != @order.order_number
      raise VerificationError, "別の注文のQRコードです"
    end

    allocation = @box.allocations.find_by(id: allocation_id)
    if allocation.nil?
      raise VerificationError, "この伝票の引当明細にないQRコードです"
    end

    stock = allocation.stock
    if stock.product.code != product_code ||
       stock.shelf.location.code != location_code ||
       stock.shelf.code != shelf_code
      raise VerificationError, "ロケーション・棚または商品が一致しません"
    end

    allocation
  end

  # 棚QRを検証し、対象の棚を返す。失敗時は VerificationError を raise する。
  def find_shelf(code)
    parts = code.to_s.strip.split(":")
    unless parts.size == 4 && parts[0] == Shelf::QR_PREFIX
      raise VerificationError, "棚QRコードの形式が正しくありません"
    end

    _tag, warehouse_code, location_code, shelf_code = parts

    warehouse = Warehouse.find_by(code: warehouse_code)
    location = warehouse&.locations&.find_by(code: location_code)
    shelf = location&.shelves&.find_by(code: shelf_code)
    raise VerificationError, "棚が見つかりません" if shelf.nil?

    shelf
  end
end
