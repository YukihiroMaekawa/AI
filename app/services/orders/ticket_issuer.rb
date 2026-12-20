# frozen_string_literal: true

class Orders::TicketIssuer
  class InvalidStatus < StandardError; end
  class NoSeatsAvailable < StandardError; end

  def initialize(order)
    @order = order
  end

  def call
    @order.transaction do
      @order.lock!
      return @order if @order.tickets_issued?
      raise InvalidStatus, "発券できるチケットがありません" unless @order.ticket_issuable?

      issue_digital_tickets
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

  private

  def issue_digital_tickets
    application = @order.ticket_application
    choice = application&.winning_choice
    @order.digital_ticket_lines.each do |line|
      seats = seat_assignments_for(application, line.quantity)
      line.quantity.times do |index|
        seat = seats[index]
        line.ticket_issuances.create!(
          issuance_method: line.product_variant.ticket_issuance_method,
          ticket_code: ticket_code(line.product_variant.ticket_issuance_method),
          issued_at: Time.current,
          performance: seat && choice.performance,
          seat: seat
        )
      end
    end
  end

  def seat_assignments_for(application, quantity)
    return [] unless application

    TicketApplications::SeatAssigner.call(application: application, quantity: quantity)
  rescue TicketApplications::SeatAssigner::NoSeatsAvailable => e
    raise NoSeatsAvailable, e.message
  end

  def ticket_code(issuance_method)
    return SecureRandom.random_number(10**12).to_s.rjust(12, "0") if issuance_method == "convenience_store"

    SecureRandom.urlsafe_base64(24)
  end
end
