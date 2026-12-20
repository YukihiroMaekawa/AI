# frozen_string_literal: true

class TicketLotteryScheduleJob < ApplicationJob
  queue_as :default

  def perform
    now = Time.current
    SalesUnit.where(sale_method: "lottery", lottery_drawn_at: nil)
             .where(draw_at: ..now).find_each do |sales_unit|
      sales_unit.with_lock do
        next if sales_unit.lottery_drawn_at || sales_unit.lottery_batch_started_at

        sales_unit.update!(lottery_batch_started_at: now)
        BatchStarter.call(
          kind: "ticket_lottery",
          job: TicketLotteryBatchJob,
          input: { sales_unit_id: sales_unit.id, trigger: "auto" }
        )
      end
    end

    TicketApplications::Expire.call(at: now)
    TicketApplications::SendPaymentReminders.call(at: now)
  end
end
