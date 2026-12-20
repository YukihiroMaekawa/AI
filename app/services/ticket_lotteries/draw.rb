# frozen_string_literal: true

class TicketLotteries::Draw
  class NotReady < StandardError; end

  def self.call(sales_unit:, at: Time.current)
    new(sales_unit, at).call
  end

  def initialize(sales_unit, at)
    @sales_unit = sales_unit
    @at = at
  end

  def call
    applications = []
    sales_unit.with_lock do
      raise NotReady, "抽選方式の販売単位ではありません" unless sales_unit.lottery?
      raise NotReady, "抽選日時前です" if sales_unit.draw_at.blank? || sales_unit.draw_at > at
      next if sales_unit.lottery_drawn_at.present?

      applications = sales_unit.ticket_applications.where(status: "applying").to_a.shuffle
      TicketApplications::Allocator.call(applications: applications, at: at)
      sales_unit.update!(lottery_drawn_at: at)
    end

    applications.each do |application|
      TicketApplicationMailer.result(application).deliver_later if application.customer.email.present?
    end
    applications
  end

  private

  attr_reader :sales_unit, :at
end
