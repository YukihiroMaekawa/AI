# frozen_string_literal: true

class TicketApplications::SendPaymentReminders
  REMINDER_WINDOW = 24.hours

  def self.call(at: Time.current)
    TicketApplication.where(status: "won", payment_reminded_at: nil)
                     .where(payment_deadline_at: at..(at + REMINDER_WINDOW))
                     .includes(:customer).find_each do |application|
      application.with_lock do
        next unless application.status == "won" && application.payment_reminded_at.nil?
        next if application.customer.email.blank?

        application.update!(payment_reminded_at: at)
        TicketApplicationMailer.payment_reminder(application).deliver_later
      end
    end
  end
end
