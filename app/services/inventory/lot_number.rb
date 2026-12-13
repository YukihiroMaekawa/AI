# frozen_string_literal: true

# ロット番号の採番ルール（SSOT）。
# 在庫レコードの作成時にシステムが自動で振る:
# LOT-YYYYMMDD-<在庫IDの下6桁>（日付は在庫の作成日）。
# 伝票番号（Shipping::SlipNumber）と同じ流儀で、日付とIDから決定的に決まるため
# 連番テーブルは持たない。既存データへの付与（マイグレーション）も同じ形式。
module Inventory::LotNumber
  def self.for_stock(stock)
    "LOT-#{stock.created_at.strftime('%Y%m%d')}-#{format('%06d', stock.id % 1_000_000)}"
  end
end
