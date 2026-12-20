# frozen_string_literal: true

class TruckDispatchesController < ApplicationController
  def index
    render inertia: "truck_dispatches/index",
           props: Shipping::TruckDispatch::Proposal.call(delivery_date: params[:delivery_date])
  end

  def confirm
    count = Shipping::TruckDispatch::Confirm.call(
      delivery_date: params[:delivery_date],
      departure_time: params[:departure_time],
      assignments: Array(params[:assignments]).map { |assignment|
        assignment.permit(:box_id, :truck_id, :visit_order).to_h
      }
    )
    redirect_to truck_dispatches_path(delivery_date: params[:delivery_date]),
                notice: "#{count}箱の配車を確定しました"
  rescue Shipping::TruckDispatch::Confirm::InvalidAssignment,
         Shipping::TruckDispatch::ArrivalWindowCalculator::InvalidDepartureTime,
         Shipping::TruckDispatch::ArrivalWindowCalculator::InvalidRoute,
         ActiveRecord::RecordInvalid => e
    redirect_to truck_dispatches_path(delivery_date: params[:delivery_date]),
                inertia: { errors: { base: e.message } }
  end

  def recalculate
    count = Shipping::TruckDispatch::ArrivalWindowCalculator.call(
      delivery_date: params[:delivery_date], departure_time: params[:departure_time]
    )
    redirect_to truck_dispatches_path(delivery_date: params[:delivery_date]),
                notice: "#{count}件の到着時間帯を再計算しました"
  rescue Shipping::TruckDispatch::ArrivalWindowCalculator::InvalidDeliveryDate,
         Shipping::TruckDispatch::ArrivalWindowCalculator::InvalidDepartureTime,
         Shipping::TruckDispatch::ArrivalWindowCalculator::InvalidRoute,
         ActiveRecord::RecordInvalid => e
    redirect_to truck_dispatches_path(delivery_date: params[:delivery_date]),
                inertia: { errors: { base: e.message } }
  end
end
