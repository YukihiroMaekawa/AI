# frozen_string_literal: true

# 検品は箱（伝票）単位で行う
class InspectionsController < ApplicationController
  include ShipmentBoxLookup

  def show
    render inertia: "orders/inspection", props: { inspection: ShipmentBoxSerializer.new(@box).inspection }
  end

  # 伝票QRと棚QR（または手入力コード）を照合する。JSONで結果を返す。
  def check
    result = Shipping::InspectionVerifier::Verify.new(@box).call(params[:slip_code], params[:shelf_code])
    render json: result.merge(inspection: ShipmentBoxSerializer.new(@box).inspection)
  end

  # 伝票QRの読み取り値から対象明細を返す（ステップ1の対象表示用）。JSONで結果を返す。
  def lookup
    result = Shipping::InspectionVerifier::Lookup.new(@box).call(params[:slip_code])
    line = nil
    if result[:result] == "ok"
      line = ShipmentBoxSerializer.new(@box).inspection[:lines].find { |l| l[:allocation_id] == result[:allocation_id] }
    end
    render json: result.merge(line: line)
  end

  private

  def packed_order_required_message
    "検品は箱割り済みの注文のみ可能です"
  end
end
