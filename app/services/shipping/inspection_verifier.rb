# frozen_string_literal: true

# 検品の照合と検品記録の名前空間。検品は箱（伝票）単位で、
# 2つのQRを続けて読み取る:
#   1. 伝票QR: Allocation#qr_payload と対になる
#        CHK1:注文番号:商品コード:ロケーションコード:棚コード:引当ID
#   2. 棚QR: Shelf#qr_payload と対になる
#        SHELF1:倉庫コード:ロケーションコード:棚コード
# 実行は配下の実行クラス（.call）を呼び出し側が直接呼び、
# QRの検証・解決は CodeResolver が担う:
# - 対象特定（照会）: Lookup、照合と検品記録: Verify
#
# 戻り値は { result: "ok" | "ng", ok: Boolean, message: String } のハッシュで、
# 成功時のみ allocation_id を含む。
# 内部の検証失敗は VerificationError で表し、公開メソッドがエラーハッシュに変換する。
class Shipping::InspectionVerifier
  # QRの検証失敗（形式不正・対象が見つからない等）。message がそのまま画面に出る。
  class VerificationError < StandardError; end
end
