# frozen_string_literal: true

# 箱割り: 引当済み注文の引当を「箱」（伝票単位）に振り分ける。
# ルール:
# - 配送種別ごとに分ける（通常／メール便／クール便は別伝票）。両フラグが付く商品はない前提
# - 箱の容量は100（容積率の合計）。溢れる場合は次の箱にする
# - 容積率が未設定の商品は容積を消費しない（同じ種別の箱に同梱する）
# - 1つの引当が複数箱に分かれることもある（箱の中身は ShipmentBoxItem が数量を持つ）
# - 箱の中ではロケ棚が混ざってよい
class BoxPacker
  class InvalidStatus < StandardError; end
  class AlreadyShipped < StandardError; end

  # 伝票番号の枝番はこの順に振る
  GROUP_ORDER = %w[normal mail cool].freeze
  BOX_CAPACITY = 100

  def initialize(order)
    @order = order
  end

  def pack!
    raise InvalidStatus, "引当済みの注文のみ箱割りできます" unless @order.allocated?

    Order.transaction do
      sequence = 0
      grouped = @order.allocations.ordered.group_by { |alloc| delivery_type_of(alloc) }
      GROUP_ORDER.each do |type|
        allocations = grouped[type]
        next if allocations.blank?

        fill_boxes(allocations).each do |box_items|
          sequence += 1
          box = @order.shipment_boxes.create!(
            sequence: sequence,
            delivery_type: type,
            slip_number: "#{@order.slip_number}-#{format('%02d', sequence)}",
            status: "packed"
          )
          box_items.each do |item|
            box.items.create!(allocation: item[:allocation], quantity: item[:quantity])
          end
        end
      end
      @order.update!(status: "packed")
    end
    @order
  end

  # 箱割りを取り消して引当済みに戻す（出庫済みの箱がある場合は不可）
  def unpack!
    raise InvalidStatus, "箱割り済みの注文のみ取り消せます" unless @order.packed?
    raise AlreadyShipped, "出庫済みの箱があるため箱割りを取り消せません" if @order.shipment_boxes.any?(&:shipped?)

    Order.transaction do
      @order.shipment_boxes.destroy_all
      @order.update!(status: "allocated")
    end
    @order
  end

  private

  def delivery_type_of(allocation)
    product = allocation.stock.product
    return "mail" if product.mail_delivery
    return "cool" if product.cool_delivery

    "normal"
  end

  # 引当の並び順（ロケ・棚の若い順）のまま、容量100に詰めていく。
  # [{ allocation:, quantity: }, ...] の配列（=箱）の配列を返す
  def fill_boxes(allocations)
    boxes = []
    allocations.each do |allocation|
      rate = allocation.stock.product.volume_rate || 0
      remaining = allocation.quantity
      while remaining.positive?
        box = boxes.last
        if box.nil? || (rate.positive? && box[:used] + rate > BOX_CAPACITY)
          box = { items: [], used: 0 }
          boxes << box
        end
        take = if rate.zero?
                 remaining
               else
                 [ remaining, (BOX_CAPACITY - box[:used]) / rate ].min
               end
        box[:items] << { allocation: allocation, quantity: take }
        box[:used] += rate * take
        remaining -= take
      end
    end
    boxes.map { |box| box[:items] }
  end
end
