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
      performance.ticket_capacity - reserved_tickets(performance.id)
    end

    applications.each do |application|
      award(application, remaining)
      raise SoldOut, "希望公演に空席がありません" if first_come && application.status != "won"
    end
  end

  private

  attr_reader :applications, :at, :first_come

  def reserved_tickets(performance_id)
    ApplicationChoice.joins(ticket_application: :sales_unit)
                     .where(performance_id: performance_id, result: "won")
                     .where(
                       "ticket_applications.status = 'paid' OR " \
                       "(ticket_applications.status = 'won' AND " \
                       "ticket_applications.payment_deadline_at > ?)",
                       at
                     )
                     .sum("ticket_applications.quantity")
  end

  def award(application, remaining)
    choices = application.application_choices.to_a.sort_by(&:priority)
    winner = choices.find do |choice|
      remaining.fetch(choice.performance_id, 0) >= application.quantity
    end
    choices.each { |choice| choice.update!(result: choice == winner ? "won" : "lost") }
    return application.update!(status: "lost") unless winner

    remaining[winner.performance_id] -= application.quantity
    application.update!(status: "won")
  end
end
