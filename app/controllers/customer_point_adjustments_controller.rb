# frozen_string_literal: true

# 顧客ポイントの手動増減（顧客詳細画面のフォームから）。
# 残高増減と台帳記録は Customers::CustomerPoints::Adjust に委ね、
# ここはパラメータ解釈と応答だけを行う。
class CustomerPointAdjustmentsController < ApplicationController
  before_action :set_customer

  def create
    Customers::CustomerPoints::Adjust.call(
      @customer,
      direction: adjustment_params[:direction],
      points: adjustment_params[:points],
      reason: adjustment_params[:reason]
    )
    redirect_to customer_path(@customer), notice: "ポイントを調整しました"
  rescue Customers::CustomerPoints::InvalidAdjustment, Customers::CustomerPoints::ExceedsBalance => e
    redirect_to customer_path(@customer), inertia: { errors: { base: e.message } }
  end

  private

  def set_customer
    @customer = Customer.find(params[:customer_id])
  end

  def adjustment_params
    params.require(:point_adjustment).permit(:direction, :points, :reason)
  end
end
