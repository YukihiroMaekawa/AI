# frozen_string_literal: true

# 出庫処理。箱（伝票）単位で出庫する。
# 箱の中身の数量だけ在庫数・引当済み数を減らし、箱を「出庫済」にする。
# 注文ステータスは箱の状態から再計算する（全箱出庫で出荷済、
# 返品済みの箱が混ざっていれば一部返品など）。まとめ出荷の箱では
# 同梱した全注文のステータスを再計算する。
# 検品が完了していない箱は出庫できない。
class Shipping::BoxShipper
  class Error < StandardError; end
  class NotPacked < Error; end
  class NotInspected < Error; end
  class InsufficientStock < Error; end

  def initialize(box)
    @box = box
  end

  def call
    raise NotPacked, "箱割り済みの箱のみ出庫できます" unless @box.status == "packed"

    items = @box.items.includes(allocation: :stock).to_a
    if items.any? { |item| !item.allocation.inspected? }
      raise NotInspected, "検品が完了していない明細があります"
    end

    Order.transaction do
      decrement_stocks!(items)
      @box.update!(status: "shipped", shipped_at: Time.current)
      @box.member_orders.each(&:refresh_status_from_boxes!)
    end
    Webhooks::Dispatcher.dispatch_event("shipment.completed", @box)
    @box
  end

  private

  # 箱の中身の分だけ、在庫数と引当済み数を減らす（行ロックを取ってから確認する）。
  # 引当済み分の廃棄で在庫数が引当済み数を下回っている場合も、ここで
  # 在庫不足エラーとして表面化させる（廃棄の時点では止めない）
  def decrement_stocks!(items)
    items.each do |item|
      stock = item.allocation.stock
      stock.lock!
      if stock.quantity < item.quantity || stock.quantity < stock.allocated_quantity
        raise InsufficientStock,
              "在庫が不足しています（#{stock.product.code}: " \
              "在庫数#{stock.quantity}、引当済み数#{stock.allocated_quantity}、出庫数#{item.quantity}）"
      end

      stock.update!(quantity: stock.quantity - item.quantity,
                    allocated_quantity: stock.allocated_quantity - item.quantity)
    end
  end
end
