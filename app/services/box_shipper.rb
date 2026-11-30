# frozen_string_literal: true

# 出庫処理。箱（伝票）単位で出庫する。
# 箱の中身の数量だけ在庫数・引当済み数を減らし、箱を「出庫済」にする。
# 全部の箱が出庫されたら注文を「出荷済」にする。
# 検品が完了していない箱は出庫できない。
class BoxShipper
  class Error < StandardError; end
  class NotPacked < Error; end
  class NotInspected < Error; end
  class InsufficientStock < Error; end

  def initialize(box)
    @box = box
    @order = box.order
  end

  def ship!
    raise NotPacked, "箱割り済みの箱のみ出庫できます" if @box.shipped?

    items = @box.items.includes(allocation: :stock).to_a
    if items.any? { |item| item.allocation.inspected_at.nil? }
      raise NotInspected, "検品が完了していない明細があります"
    end

    Order.transaction do
      items.each do |item|
        stock = item.allocation.stock
        stock.lock!
        if stock.quantity < item.quantity
          raise InsufficientStock, "在庫が不足しています（#{stock.product.code}）"
        end

        stock.update!(quantity: stock.quantity - item.quantity,
                      allocated_quantity: stock.allocated_quantity - item.quantity)
      end
      @box.update!(status: "shipped", shipped_at: Time.current)
      # 「全箱出庫か」はDBへ問い合わせて判定する。メモリ上の関連は、
      # 関連ロード済みの order から別オブジェクトの箱を出庫した場合に古くなる
      @order.update!(status: "shipped") unless @order.shipment_boxes.where.not(status: "shipped").exists?
    end
    WebhookDispatcher.dispatch(
      event: "shipment.completed",
      data: WebhookPayload.data_for("shipment.completed", @box),
      subject_label: WebhookPayload.subject_label(@box)
    )
    @box
  end
end
