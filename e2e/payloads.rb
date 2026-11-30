# frozen_string_literal: true

# E2Eテスト用: 画面操作で作った注文の箱情報（伝票番号・検品用QRペイロード）と
# 箱割り番号を JSON で標準出力に書き出す。
# 実行: bin/rails runner -e test e2e/payloads.rb <注文番号>
# （full-flow.spec.ts が helpers の fetchOrderBoxes 経由で呼ぶ。
#   検品画面の手入力フォールバックに必要な QR ペイロードは、実際の QR 読み取りの
#   代わりに seed.rb と同じ経路＝テスト用DBから得る）

require "json"

order = Order.find_by!(order_number: ARGV.fetch(0))
boxes = order.shipment_boxes.ordered.map do |box|
  pairs = box.items.map { |item|
    [ item.allocation.qr_payload, item.allocation.stock.shelf.qr_payload ]
  }.uniq(&:first)
  {
    slip_number: box.slip_number,
    delivery_type: box.delivery_type,
    payloads: pairs.map(&:first),
    shelf_payloads: pairs.map(&:last)
  }
end
run = order.shipment_boxes.first&.packing_run
puts JSON.generate({ packing_run_id: run&.id, boxes: boxes })
