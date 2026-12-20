# frozen_string_literal: true

class TicketLotteryBatchJob < ApplicationJob
  include BatchJob

  queue_as :default

  private

  def run_batch(batch)
    sales_unit = SalesUnit.find(batch.input.fetch("sales_unit_id"))
    applications = TicketLotteries::Draw.call(sales_unit: sales_unit)
    record_total_count(batch, applications.size)
    batch.finish!(
      success_count: applications.size,
      failure_count: 0,
      details: applications.map do |application|
        { "label" => application.customer.code, "ok" => true,
          "reason" => application.status_label }
      end
    )
  rescue
    sales_unit&.update_column(:lottery_batch_started_at, nil) if
      sales_unit&.lottery_drawn_at.nil?
    raise
  end
end
