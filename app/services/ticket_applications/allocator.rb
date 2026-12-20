# frozen_string_literal: true

class TicketApplications::Allocator
  class SoldOut < StandardError; end

  def self.call(applications:, at: Time.current, first_come: false)
    new(applications, at, first_come).call
  end

  def initialize(applications, at, first_come)
    @applications = applications
    @at = at
    @first_come = first_come
  end

  def call
    performance_ids = applications.flat_map do |application|
      application.application_choices.map(&:performance_id)
    end.uniq.sort
    performances = Performance.where(id: performance_ids).order(:id).lock.index_by(&:id)
    remaining = performances.transform_values do |performance|
      seat_counts = Seat.where(venue_id: performance.venue_id).group(:seat_type).count
      total_capacity = [ performance.ticket_capacity, seat_counts.values.sum ].min
      reserved_by_type = seat_counts.keys.index_with do |seat_type|
        reserved_tickets(performance.id, seat_type: seat_type)
      end
      {
        total: total_capacity - reserved_tickets(performance.id),
        by_type: seat_counts.to_h do |seat_type, capacity|
          [ seat_type, capacity - reserved_by_type.fetch(seat_type) ]
        end
      }
    end

    applications.each do |application|
      award(application, remaining)
      raise SoldOut, "希望公演に空席がありません" if first_come && application.status != "won"
    end
  end

  private

  attr_reader :applications, :at, :first_come

  def reserved_tickets(performance_id, seat_type: nil)
    choices = ApplicationChoice.joins(:ticket_application)
                               .where(performance_id: performance_id, result: "won")
                               .where(
                                 "ticket_applications.status = 'paid' OR " \
                                 "(ticket_applications.status = 'won' AND " \
                                 "ticket_applications.payment_deadline_at > ?)",
                                 at
                               )
    choices = choices.where(seat_type: seat_type) if seat_type
    choices.sum("ticket_applications.quantity")
  end

  def award(application, remaining)
    choices = application.application_choices.to_a.sort_by(&:priority)
    winner = choices.find do |choice|
      remaining_for_choice = remaining.fetch(choice.performance_id)
      enough_total = remaining_for_choice[:total] >= application.quantity
      enough_seat_type = choice.seat_type.blank? ||
        remaining_for_choice[:by_type].fetch(choice.seat_type, 0) >= application.quantity
      enough_total && enough_seat_type
    end
    choices.each { |choice| choice.update!(result: choice == winner ? "won" : "lost") }
    return application.update!(status: "lost") unless winner

    remaining_for_winner = remaining.fetch(winner.performance_id)
    remaining_for_winner[:total] -= application.quantity
    remaining_for_winner[:by_type][winner.seat_type] -= application.quantity if
      winner.seat_type.present?
    application.update!(status: "won")
  end
end
