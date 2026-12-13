# frozen_string_literal: true

# 検品は箱（伝票）単位で行う
class InspectionsController < ApplicationController
  include ShipmentBoxLookup

  def show
    render inertia: "orders/inspection", props: { inspection: inspection_data }
  end

  # 伝票QRと棚QR（または手入力コード）を照合する。JSONで結果を返す。
  def check
    result = Shipping::InspectionVerifier::Verify.new(@box).call(params[:slip_code], params[:shelf_code])
    render json: result.merge(inspection: inspection_data)
  end

  # 伝票QRの読み取り値から対象明細を返す（ステップ1の対象表示用）。JSONで結果を返す。
  def lookup
    result = Shipping::InspectionVerifier::Lookup.new(@box).call(params[:slip_code])
    line = nil
    if result[:result] == "ok"
      line = inspection_data[:lines].find { |l| l[:allocation_id] == result[:allocation_id] }
    end
    render json: result.merge(line: line)
  end

  private

  def packed_order_required_message
    "検品は箱割り済みの注文のみ可能です"
  end

  def inspection_data
    lines = BoxLinesSerializer.new(@box).lines { |_item, alloc, serializer|
      {
        allocation_id: alloc.id,
        product_code: serializer.product_code,
        product_name: serializer.product_name,
        inspected: serializer.inspected
      }
    }
    order_fields = OrderSerializer.new(@order).base.slice(:order_number)
    {
      box_id: @box.id,
      order_id: @order.id,
      order_numbers_label: @box.order_numbers.join("、"),
      **order_fields,
      slip_number: @box.slip_number,
      delivery_type_label: @box.delivery_type_label,
      lines: lines,
      completed: lines.all? { |line| line[:inspected] }
    }
  end
end
