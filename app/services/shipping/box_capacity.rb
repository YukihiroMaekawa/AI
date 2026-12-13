# frozen_string_literal: true

# 箱詰めの容積ルールの定義（SSOT）。
# 箱の容量は CAPACITY（=100）で、商品1個が消費する容積が「容積率」。
# 容積率が未設定の商品は容積を消費しない（消費量 0 として同梱する）。
# 商品マスターの「1箱に入る個数」表示（Product#units_per_box）も、
# 箱割り（Shipping::BoxFiller）の詰め込み計算も、この定義から導く。
module Shipping::BoxCapacity
  CAPACITY = 100

  # 1箱に入る個数（例: 容積率20 → 5個）。容積率が未設定なら nil
  def self.units_per_box(volume_rate)
    return nil if volume_rate.blank?

    CAPACITY / volume_rate
  end

  # 商品1個が消費する容積（容積率そのもの。未設定は 0 = 容積を消費しない）
  def self.per_unit(volume_rate)
    volume_rate || 0
  end
end
