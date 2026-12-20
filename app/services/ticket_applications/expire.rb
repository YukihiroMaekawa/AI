# frozen_string_literal: true

class TicketApplications::Expire
  def self.call(at: Time.current)
    TicketApplication.where(status: "won").where(payment_deadline_at: ..at).find_each do |application|
      application.with_lock do
        application.update!(status: "expired") if
          application.status == "won" && application.payment_deadline_at <= at
      end
    end
  end
end
