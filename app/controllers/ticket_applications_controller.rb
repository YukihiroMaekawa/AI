# frozen_string_literal: true

class TicketApplicationsController < ApplicationController
  wrap_parameters :ticket_application,
                   include: %i[sales_unit_id customer_id quantity choices companion_names]

  def index
    now = Time.current
    sales_units = SalesUnit.includes(:tour)
                           .where(application_starts_at: ..now, application_ends_at: now..)
                           .order(:application_starts_at, :id)
    render inertia: "ticket_applications/index", props: {
      sales_units: sales_units.map { |sales_unit| sale_unit_options(sales_unit) },
      draw_sales_units: SalesUnit.includes(:tour)
                                 .where(sale_method: "lottery", lottery_drawn_at: nil)
                                 .where(draw_at: ..now).order(:draw_at)
                                 .map { |sales_unit| { id: sales_unit.id, label: sales_unit.label } },
      customers: Customer.labeled_options,
      applications: TicketApplication.includes(
        :customer, { sales_unit: :tour },
        application_choices: [ { performance: :venue }, :product_variant ]
      ).order(created_at: :desc).limit(100).map { |application| serialize(application) }
    }
  end

  def draw
    sales_unit = SalesUnit.find(params.require(:sales_unit_id))
    TicketLotteries::Draw.call(sales_unit: sales_unit)
    redirect_to ticket_applications_path, notice: "抽選を実行しました"
  rescue TicketLotteries::Draw::NotReady => e
    redirect_to ticket_applications_path, alert: e.message
  end

  def create
    application = TicketApplications::Create.call(
      sales_unit: SalesUnit.find(application_params[:sales_unit_id]),
      customer: Customer.find(application_params[:customer_id]),
      quantity: application_params[:quantity],
      choices: Array(application_params[:choices]).map(&:to_h)
    )
    redirect_to ticket_applications_path,
                notice: application.status == "won" ? "先着申込を受け付けました" : "申込を受け付けました"
  rescue TicketApplications::Create::NotOpen, TicketApplications::Allocator::SoldOut => e
    redirect_to ticket_applications_path, inertia: { errors: { base: e.message } }
  rescue ActiveRecord::RecordInvalid => e
    redirect_to ticket_applications_path,
                inertia: { errors: e.record.errors.to_hash(true) }
  end

  def confirm_payment
    application = TicketApplication.find(params[:id])
    order = TicketApplications::ConfirmPayment.call(
      application: application,
      payment_method: params.require(:payment_method)
    )
    redirect_to ticket_applications_path, notice: "入金を確認し、注文 #{order.order_number} を登録しました"
  rescue TicketApplications::ConfirmPayment::InvalidStatus => e
    redirect_to ticket_applications_path, alert: e.message
  rescue ActiveRecord::RecordInvalid => e
    redirect_to ticket_applications_path,
                inertia: { errors: e.record.errors.to_hash(true) }
  end

  def companions
    application = TicketApplication.find(params[:id])
    return redirect_to ticket_applications_path, alert: "当選後のみ同行者を登録できます" unless
      application.status.in?(%w[won paid])

    application.update!(companion_names: params.require(:ticket_application).permit(:companion_names)[:companion_names])
    redirect_to ticket_applications_path, notice: "同行者を登録しました"
  rescue ActiveRecord::RecordInvalid => e
    redirect_to ticket_applications_path,
                inertia: { errors: e.record.errors.to_hash(true) }
  end

  private

  def application_params
    params.require(:ticket_application).permit(
      :sales_unit_id, :customer_id, :quantity,
      choices: %i[performance_id product_variant_id priority seat_type]
    )
  end

  def sale_unit_options(sales_unit)
    performances = Performance.where(tour_id: sales_unit.tour_id).includes(:venue).ordered.filter_map do |performance|
      variants = ProductVariant.joins(product: :product_plan)
                              .where(products: { venue_id: performance.venue_id },
                                     product_plans: { sales_unit_id: sales_unit.id })
                              .includes(:product).ordered
      next if variants.empty?

      {
        id: performance.id,
        label: performance.label,
        ticket_variants: variants.map { |variant| { id: variant.id, label: variant.label } },
        seat_types: Seat.where(venue_id: performance.venue_id).distinct
                       .order(:seat_type).pluck(:seat_type)
      }
    end
    {
      id: sales_unit.id,
      label: sales_unit.label,
      sale_method: sales_unit.sale_method,
      seat_type_selection_enabled: sales_unit.seat_type_selection_enabled,
      performances: performances
    }
  end

  def serialize(application)
    {
      id: application.id,
      customer_label: application.customer.label,
      sales_unit_label: application.sales_unit.label,
      quantity: application.quantity,
      status: application.status,
      status_label: application.status_label,
      payment_deadline_at: application.payment_deadline_at.in_time_zone.strftime("%Y-%m-%d %H:%M"),
      winning_performance: application.winning_choice&.performance&.label,
      winning_seat_type: application.winning_choice&.seat_type,
      order_number: application.order&.order_number,
      companion_names: application.companion_names,
      can_edit_companions: application.status.in?(%w[won paid]),
      can_confirm_payment: application.status == "won" &&
        application.payment_deadline_at >= Time.current
    }
  end
end
