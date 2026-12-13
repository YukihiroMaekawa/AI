# frozen_string_literal: true

# 返品の登録（箱にネストした単一リソース）と返品履歴・在庫戻し。
# 登録時点では在庫を変更せず、在庫戻しは Shipping::ReturnRestocker が行う。
# 箱・注文のステータス連動と業務ルール（出庫済みの箱のみ・1箱1回・
# 在庫戻し後は取消不可）は ShipmentReturn モデルが担保する。
class ShipmentReturnsController < ApplicationController
  before_action :set_box, only: %i[new create]

  # 返品履歴（一覧）
  def index
    scope = ShipmentReturn.recent.includes(
      :return_reason,
      shipment_box: [ :order, { items: { allocation: { order_line: :order } } } ]
    )
    returns, pagination = paginate(scope)

    render inertia: "shipment_returns/index", props: {
      shipment_returns: returns.map { |record| ShipmentReturnSerializer.new(record).base },
      pagination: pagination
    }
  end

  def new
    return redirect_unavailable_box if @box.shipment_return.present?

    render inertia: "shipment_returns/new", props: {
      box: ShipmentBoxSerializer.new(@box).return_box,
      return_reasons: ReturnReason.labeled_options
    }
  end

  def create
    reason = find_reason
    if reason.nil?
      return redirect_to new_shipment_box_return_path(@box),
                         inertia: { errors: { base: "返品理由を選択してください" } }
    end

    record = ShipmentReturn.new(shipment_box: @box, return_reason: reason)
    if record.save
      redirect_to shipment_returns_path
    elsif @box.shipment_return.present?
      redirect_unavailable_box
    else
      redirect_with_errors(new_shipment_box_return_path(@box), record)
    end
  end

  def destroy
    destroy_and_redirect(ShipmentReturn.find(params[:id]), shipment_returns_path)
  end

  # 在庫戻し（箱の全量を元の棚・ロットへ戻す。1回までで、戻し後は取消不可）
  def restock
    Shipping::ReturnRestocker.new(ShipmentReturn.find(params[:id])).call
    redirect_to shipment_returns_path
  rescue Shipping::ReturnRestocker::Error => e
    redirect_to shipment_returns_path, inertia: { errors: { base: e.message } }
  end

  private

  def set_box
    @box = ShipmentBox.find(params[:shipment_box_id])
    return if @box.shipped?

    redirect_to shipments_path, inertia: { errors: { base: "出荷済みの箱のみ返品登録できます" } }
  end

  # 登録済みの箱はフォーム自体を出さず、出庫一覧へ戻す
  def redirect_unavailable_box
    redirect_to shipments_path, inertia: { errors: { base: "この箱は返品登録済みです" } }
  end

  def find_reason
    ReturnReason.find_by(id: return_params[:return_reason_id])
  end

  def return_params
    params.require(:shipment_return).permit(:return_reason_id)
  end
end
