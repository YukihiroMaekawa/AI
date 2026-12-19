# frozen_string_literal: true

# 顧客ポイントの手動増減（顧客詳細画面のフォームから）。
# 残高増減と台帳記録は Customers::CustomerPoints::Adjust に委ね、
# ここはパラメータ解釈と応答だけを行う。
class CustomerPointAdjustmentsController < ApplicationController
  before_action :set_customer

  def new
    attributes = adjustment_params
    render inertia: "customers/point_adjustment_requests/new", props: {
      customer: { id: @customer.id, code: @customer.code, name: @customer.name },
      adjustment: {
        direction: attributes[:direction].presence || "increase",
        points: attributes[:points].to_s,
        reason: attributes[:reason].to_s
      },
      approvers: User.active.confirmed.where.not(id: current_user.id).order(:name, :email)
                     .map { |user| { value: user.id.to_s, label: user.name, email: user.email } }
    }
  end

  def create
    adjustment_request = Customers::CustomerPointAdjustmentRequests::Create.call(
      customer: @customer,
      requester: current_user,
      approver_id: adjustment_params[:approver_id],
      direction: adjustment_params[:direction],
      points: adjustment_params[:points],
      reason: adjustment_params[:reason]
    )
    redirect_to point_adjustment_request_path(adjustment_request),
                notice: "ポイント増減を申請しました"
  rescue ActiveRecord::RecordNotFound
    redirect_to new_customer_point_adjustment_path(
      @customer, point_adjustment: adjustment_params.except(:approver_id)
    ),
                inertia: { errors: { approver_id: [ "承認者を選択してください" ] } }
  rescue ActiveRecord::RecordInvalid => e
    redirect_to new_customer_point_adjustment_path(
      @customer, point_adjustment: adjustment_params.except(:approver_id)
    ),
                inertia: { errors: e.record.errors.to_hash(true) }
  end

  private

  def set_customer
    @customer = Customer.find(params[:customer_id])
  end

  def adjustment_params
    params.fetch(:point_adjustment, ActionController::Parameters.new)
          .permit(:direction, :points, :reason, :approver_id)
  end
end
