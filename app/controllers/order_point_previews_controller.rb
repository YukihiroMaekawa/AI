# frozen_string_literal: true

# 注文登録・編集画面のポイント表示（残高・期限・利用可能上限・
# 付与見込み）を入力中の明細から計算してJSONで返す読み取り専用入口。
# 計算は Orders::PointPreview が正で、ここはパラメータの受け渡しだけ。
class OrderPointPreviewsController < ApplicationController
  # POST /orders/point_preview
  def preview
    customer = Customer.find_by(id: params[:customer_id])
    return render json: { error: "顧客が見つかりません" }, status: :not_found if customer.nil?

    order = params[:order_id].present? ? Order.find_by(id: params[:order_id]) : nil
    # 編集中注文の現在の使用ポイントを足し戻すのは、その注文の顧客の
    # ときだけ（顧客は変更できないため、通常は一致する）
    order = nil unless order&.customer_id == customer.id

    render json: Orders::PointPreview.call(
      customer: customer, lines: line_params,
      used_points: params[:used_points], order: order
    )
  end

  private

  def line_params
    raw = params.permit(lines: [ :product_variant_id, :quantity ])[:lines] || []
    raw.map { |line| { product_variant_id: line[:product_variant_id], quantity: line[:quantity] } }
  end
end
