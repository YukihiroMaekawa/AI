# frozen_string_literal: true

class Orders::TicketIssuer
  class InvalidStatus < StandardError; end

  def initialize(order)
    @order = order
  end

  def call
    @order.transaction do
      @order.lock!
      return @order if @order.tickets_issued?
      raise InvalidStatus, "発券できるチケットがありません" unless @order.ticket_issuable?

      @order.update!(ticket_issued_at: Time.current)
      if @order.inventory_managed_lines.empty?
        @order.update!(status: "ticket_issued")
        Orders::RecordSaleAndPoints.call(@order)
      elsif @order.boxed?
        @order.refresh_status_from_boxes!
      end
    end
    @order
  end
end
