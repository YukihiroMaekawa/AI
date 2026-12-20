# frozen_string_literal: true

class CustomerDeliveryTrackingController < ApplicationController
  skip_before_action :require_login

  def show
    order_number = params[:order_number].to_s.strip
    tracking = CustomerDeliveryTracking::Lookup.call(order_number:) if order_number.present?

    render inertia: "customer_delivery_tracking/show", props: {
      order_number: order_number,
      search_performed: order_number.present?,
      tracking: tracking
    }
  end
end
