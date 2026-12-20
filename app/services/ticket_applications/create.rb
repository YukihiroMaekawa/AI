# frozen_string_literal: true

class TicketApplications::Create
  class NotOpen < StandardError; end

  def self.call(sales_unit:, customer:, quantity:, choices:, at: Time.current)
    new(sales_unit, customer, quantity, choices, at).call
  end

  def initialize(sales_unit, customer, quantity, choices, at)
    @sales_unit = sales_unit
    @customer = customer
    @quantity = quantity
    @choices = choices
    @at = at
  end

  def call
    application = nil
    sales_unit.with_lock do
      raise NotOpen, "申込期間外です" unless sales_unit.application_open?(at)
      raise NotOpen, "抽選日時を過ぎているため申込できません" if
        sales_unit.lottery? && sales_unit.draw_at <= at

      lock_performances
      application = sales_unit.ticket_applications.build(
        customer: customer,
        quantity: quantity,
        payment_deadline_at: sales_unit.payment_deadline_at
      )
      choices.each do |choice|
        application.application_choices.build(
          performance_id: choice.fetch(:performance_id),
          product_variant_id: choice.fetch(:product_variant_id),
          priority: choice.fetch(:priority),
          seat_type: choice[:seat_type]
        )
      end
      application.save!
      if sales_unit.sale_method == "first_come"
        TicketApplications::Allocator.call(applications: [ application ], at: at, first_come: true)
      end
    end
    TicketApplicationMailer.result(application).deliver_later if
      application.status.in?(%w[won lost]) && customer.email.present?
    application
  end

  private

  attr_reader :sales_unit, :customer, :quantity, :choices, :at

  def lock_performances
    ids = choices.map { |choice| choice.fetch(:performance_id).to_i }.uniq.sort
    performances = Performance.where(id: ids).order(:id).lock.to_a
    raise ActiveRecord::RecordNotFound unless performances.size == ids.size
  end
end
