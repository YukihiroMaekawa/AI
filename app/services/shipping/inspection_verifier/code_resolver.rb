# frozen_string_literal: true

# 検品QR（伝票QR・棚QR）の読み取り値を検証し、対象の引当・棚を返す。
# ペイロード形式の知識はここ（バックエンド）だけが持ち、
# フロントは生の値を送る。失敗時は VerificationError を raise する。
class Shipping::InspectionVerifier
  class CodeResolver
    def initialize(box)
      @box = box
    end

    # 伝票QRを検証し、対象の引当を返す
    def find_allocation(code)
      order_number, product_code, location_code, shelf_code, allocation_id =
        parse_slip_code(code)

      # まとめ出荷の箱では同梱注文すべての伝票QRを受け付ける
      unless @box.order_numbers.include?(order_number)
        raise VerificationError, "別の注文のQRコードです"
      end

      allocation = @box.allocations.find_by(id: allocation_id)
      if allocation.nil?
        raise VerificationError, "この伝票の引当明細にないQRコードです"
      end

      ensure_allocation_matches!(allocation, order_number, product_code,
                                 location_code, shelf_code)
      allocation
    end

    # 棚QRを検証し、対象の棚を返す
    def find_shelf(code)
      warehouse_code, location_code, shelf_code = parse_shelf_code(code)

      warehouse = Warehouse.find_by(code: warehouse_code)
      location = warehouse&.locations&.find_by(code: location_code)
      shelf = location&.shelves&.find_by(code: shelf_code)
      raise VerificationError, "棚が見つかりません" if shelf.nil?

      shelf
    end

    private

    # 伝票QR: CHK1:注文番号:商品コード:ロケーションコード:棚コード:引当ID
    def parse_slip_code(code)
      parts = code.to_s.strip.split(":")
      unless parts.size == 6 && parts[0] == Allocation::QR_PREFIX
        raise VerificationError, "伝票QRコードの形式が正しくありません"
      end

      parts[1..]
    end

    # 棚QR: SHELF1:倉庫コード:ロケーションコード:棚コード
    def parse_shelf_code(code)
      parts = code.to_s.strip.split(":")
      unless parts.size == 4 && parts[0] == Shelf::QR_PREFIX
        raise VerificationError, "棚QRコードの形式が正しくありません"
      end

      parts[1..]
    end

    # QRの記載内容と引当の実データが一致するかを確認する
    def ensure_allocation_matches!(allocation, order_number, product_code,
                                   location_code, shelf_code)
      stock = allocation.stock
      return if allocation.order.order_number == order_number &&
                stock.product.code == product_code &&
                stock.shelf.location.code == location_code &&
                stock.shelf.code == shelf_code

      raise VerificationError, "ロケーション・棚または商品が一致しません"
    end
  end
end
