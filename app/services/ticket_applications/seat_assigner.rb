# frozen_string_literal: true

class TicketApplications::SeatAssigner
  class NoSeatsAvailable < StandardError; end

  def self.call(application:, quantity:)
    new(application, quantity).call
  end

  def initialize(application, quantity)
    @application = application
    @quantity = quantity
  end

  def call
    ApplicationRecord.transaction do
      choice = application.winning_choice
      raise NoSeatsAvailable, "当選公演が見つかりません" unless choice

      performance = Performance.lock.find(choice.performance_id)
      free_seats = Seat.where(venue_id: performance.venue_id)
                       .where.not(
                         id: TicketIssuance.where(performance_id: performance.id).select(:seat_id)
                       ).order(:seat_type, :row_number, :seat_number).lock.to_a
      reserved_by_type = active_choices(performance.id).where.not(seat_type: nil)
                                                       .group(:seat_type)
                                                       .sum("ticket_applications.quantity")
      reserved_total = active_choices(performance.id).sum("ticket_applications.quantity")
      issued_by_type = TicketIssuance.joins(:seat).where(performance_id: performance.id)
                                     .group("seats.seat_type").count
      issued_total = TicketIssuance.where(performance_id: performance.id).count
      outstanding_by_type = reserved_by_type.to_h do |seat_type, count|
        [ seat_type, [ count - issued_by_type.fetch(seat_type, 0), 0 ].max ]
      end
      outstanding_total = [ reserved_total - issued_total, 0 ].max
      if free_seats.size < outstanding_total
        raise NoSeatsAvailable, "公演の座席数が当選枚数に足りません"
      end

      free_seats_by_type = free_seats.group_by(&:seat_type)
      has_insufficient_type_seats = outstanding_by_type.any? do |seat_type, count|
        free_seats_by_type.fetch(seat_type, []).size < count
      end
      if has_insufficient_type_seats
        raise NoSeatsAvailable, "希望する座席種別の座席数が当選枚数に足りません"
      end

      candidates = if choice.seat_type.present?
                     free_seats_by_type.fetch(choice.seat_type, [])
                   else
                     free_seats_by_type.flat_map do |seat_type, seats|
                       unreserved_count = seats.size - outstanding_by_type.fetch(seat_type, 0)
                       seats.sample([ unreserved_count, 0 ].max)
                     end
                   end
      selected = candidates.sample(quantity)
      raise NoSeatsAvailable, "希望する座席種別に空席がありません" unless selected&.size == quantity

      selected
    end
  end

  private

  attr_reader :application, :quantity

  def active_choices(performance_id)
    ApplicationChoice.joins(:ticket_application)
                     .where(performance_id: performance_id, result: "won")
                     .where(
                       "ticket_applications.status = 'paid' OR " \
                       "(ticket_applications.status = 'won' AND " \
                       "ticket_applications.payment_deadline_at > ?)",
                       Time.current
                     )
  end
end
