# frozen_string_literal: true

# 返品履歴画面の表示用ハッシュ組み立て。
# 操作可否（在庫戻し・取消）の判定はサーバー側（モデル）の結果を渡す。
class ShipmentReturnSerializer
  def initialize(record)
    @record = record
    @box = record.shipment_box
  end

  def base
    {
      id: @record.id,
      slip_number: @box.slip_number,
      order_number: @box.order.order_number,
      order_numbers_label: @box.order_numbers.join("、"),
      delivery_type_label: @box.delivery_type_label,
      total_quantity: @box.total_quantity,
      reason_label: @record.return_reason.label,
      returned_at: @record.created_at.iso8601,
      restocked_at: @record.restocked_at&.iso8601,
      # 操作可否の判定はサーバー側が持ち、フロントは表示に徹する
      restockable: @record.restockable?,
      cancellable: @record.cancellable?
    }
  end
end
