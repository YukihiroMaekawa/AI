# frozen_string_literal: true

# Webhook のペイロードの data 部（変更後の対象データ全体）を組み立てる。
# 形式は公開APIのレスポンス（Api::V1 のシリアライザ）を再利用する。
# 削除イベントでは、削除直前のレコードから組み立てたものを呼び出し側が渡す。
class Webhooks::Payload
  def self.data_for(event, subject, packing_run: nil)
    new(event, subject, packing_run: packing_run).data
  end

  # 履歴表示用の対象ラベル（例: 注文 ORD-2026-001）
  def self.subject_label(subject)
    case subject
    when Product then "商品 #{subject.code}"
    when Warehouse then "倉庫 #{subject.code}"
    when Location then "ロケーション #{subject.warehouse.code}/#{subject.code}"
    when Shelf then "棚 #{subject.location.warehouse.code}/#{subject.location.code}/#{subject.code}"
    when Order then "注文 #{subject.order_number}"
    when Supplier then "仕入先 #{subject.code}"
    when Customer then "顧客 #{subject.code}"
    when Coupon then "クーポン #{subject.code}"
    when InboundSchedule then "入庫予定 #{subject.schedule_number}"
    when Stock then "在庫 #{subject.product_variant.sku}（#{subject.shelf.location.code} 棚#{subject.shelf.code}）"
    when PackingRun then "箱割り番号 #{subject.id}"
    when ShipmentBox then "伝票 #{subject.slip_number}"
    when ShipmentReturn then "返品 #{subject.shipment_box.slip_number}"
    when Allocation then "注文 #{subject.order.order_number}"
    end
  end

  def initialize(event, subject, packing_run: nil)
    @event = event
    @subject = subject
    @packing_run = packing_run
  end

  def data
    case @subject
    when Product then Api::V1::ProductSerializer.new(@subject).as_json
    when Warehouse then Api::V1::WarehouseSerializer.new(@subject).as_json
    when Location then Api::V1::LocationSerializer.new(@subject).as_json
    when Shelf then Api::V1::ShelfSerializer.new(@subject).as_json
    when Stock then Api::V1::StockSerializer.new(@subject).as_json
    when Supplier then Api::V1::SupplierSerializer.new(@subject).as_json
    when Customer then Api::V1::CustomerSerializer.new(@subject).as_json
    when Coupon then Api::V1::CouponSerializer.new(@subject).as_json
    when InboundSchedule then Api::V1::InboundScheduleSerializer.new(@subject).as_json
    when Order then order_data
    when PackingRun then slip_export_data
    when ShipmentBox then Api::V1::ShipmentBoxSerializer.new(@subject).as_json
    when ShipmentReturn then Api::V1::ShipmentReturnSerializer.new(@subject).as_json
    when Allocation then inspection_data
    end
  end

  private

  # 注文系イベント。引当・箱割りは引当結果を含む表現にする。
  def order_data
    base = case @event
    when "allocation.created", "allocation.released", "packing.completed", "packing.released"
      Api::V1::AllocationSerializer.new(@subject).as_json
    else
      Api::V1::OrderSerializer.new(@subject).as_json
    end
    return base unless @event == "packing.completed"

    base.merge(
      packing_run_id: @packing_run&.id,
      boxes: @subject.shipment_boxes.ordered.map { |box| Api::V1::ShipmentBoxSerializer.new(box).as_json }
    )
  end

  # 伝票出力の対象は箱割り番号（PackingRun）。出力した伝票の一覧を持たせる。
  def slip_export_data
    {
      packing_run_id: @subject.id,
      exported_at: @subject.exported_at&.utc&.iso8601,
      boxes: @subject.shipment_boxes.ordered.map { |box| Api::V1::ShipmentBoxSerializer.new(box).as_json }
    }
  end

  # 検品の対象は引当明細。どの伝票（箱）の何が検品されたかが分かる形にする。
  def inspection_data
    stock = @subject.stock
    box_item = @subject.shipment_box_items.first
    {
      order_number: @subject.order.order_number,
      slip_number: box_item&.shipment_box&.slip_number,
      sku: stock.product_variant.sku,
      location_code: stock.shelf.location.code,
      shelf_code: stock.shelf.code,
      quantity: @subject.quantity,
      inspected_at: @subject.inspected_at&.utc&.iso8601
    }
  end
end
