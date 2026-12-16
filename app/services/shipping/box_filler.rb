# frozen_string_literal: true

# 箱の詰め込み計算: 1つの箱分けグループ（配送種別×危険物）の引当を、
# 容量（Shipping::BoxCapacity::CAPACITY）ごとの箱に振り分ける純粋な計算。
# 箱の作成・伝票採番・ステータス遷移は Shipping::BoxPacker が担い、ここでは行わない。
# ルール:
# - 詰める順番は容積率の大きい順（同率はロケーション・棚の若い順）。
#   今の箱の残り容量に収まる中で一番大きいものを詰め続け、
#   入るものが無くなったら次の箱にする（best-fit decreasing）
# - 容積率が未設定の商品は容積を消費しない（0として最後尾に回し、同じ種別の箱に同梱する）
# - 1つの引当が複数箱に分かれることもある
class Shipping::BoxFiller
  # allocations: 同じ箱分けグループの引当（ロケーション・棚の若い順に並んでいる前提。
  # 同率時の詰め順はこの並び順で確定する）
  def initialize(allocations)
    @allocations = allocations
  end

  # [{ allocation:, quantity: }, ...] の配列（=箱）の配列を返す
  def boxes
    entries = build_entries
    result = []
    while entries.any? { |entry| entry[:remaining].positive? }
      result << fill_box(entries)
    end
    result
  end

  private

  def build_entries
    entries = @allocations.each_with_index.map do |allocation, index|
      shelf = allocation.stock.shelf
      { allocation: allocation, index: index,
        rate: Shipping::BoxCapacity.per_unit(
          allocation.stock.product_variant.product_registry.volume_rate),
        location_code: shelf.location.code, shelf_code: shelf.code,
        remaining: allocation.quantity }
    end
    entries.sort_by! do |entry|
      [ -entry[:rate], entry[:location_code], entry[:shelf_code], entry[:index] ]
    end
    entries
  end

  # 1箱分を詰める。残り容量に収まる一番大きい引当を繰り返し選ぶ。
  # 容積率未設定（rate 0）は容量を消費しないため、入るものが他に無くなった時点で同梱される
  def fill_box(entries)
    items = []
    used = 0
    while (entry = entries.find { |e| e[:remaining].positive? && e[:rate] <= Shipping::BoxCapacity::CAPACITY - used })
      take = take_quantity(entry, used)
      items << { allocation: entry[:allocation], quantity: take }
      used += entry[:rate] * take
      entry[:remaining] -= take
    end
    items
  end

  # この箱に入れる個数。容積率未設定（rate 0）の商品は残り全部を同梱する。
  # 数量のある引当は、選ばれた時点で入るだけまとめて詰める
  # （1個ずつ選んでも、同じ容積率が収まる間は同じ引当が選ばれ続けるため結果は同じ）
  def take_quantity(entry, used)
    return entry[:remaining] if entry[:rate].zero?

    [ entry[:remaining], (Shipping::BoxCapacity::CAPACITY - used) / entry[:rate] ].min
  end
end
