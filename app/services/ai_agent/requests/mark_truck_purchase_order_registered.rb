# frozen_string_literal: true

class AiAgent::Requests::MarkTruckPurchaseOrderRegistered
  class Unauthorized < StandardError; end
  class AlreadyRegistered < StandardError; end

  def self.call(request, user)
    new(request, user).call
  end

  def initialize(request, user)
    @request = request
    @user = user
  end

  def call
    raise Unauthorized unless @user.can?("ai_agent_requests", "update") &&
                              @user.can?("trucks", "create")
    raise AlreadyRegistered unless @request.status == "executed" &&
                                   @request.truck_purchase_order&.ordered?

    @request.truck_purchase_order.with_lock do
      raise AlreadyRegistered unless @request.truck_purchase_order.ordered?

      @request.truck_purchase_order.update!(status: "registered", registered_at: Time.current)
    end
  end
end
