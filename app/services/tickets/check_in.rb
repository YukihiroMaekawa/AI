# frozen_string_literal: true

module Tickets
  class CheckIn
    class InvalidCode < StandardError; end
    class AlreadyCheckedIn < StandardError; end

    def self.call(ticket_code:)
      new(ticket_code: ticket_code).call
    end

    def initialize(ticket_code:)
      @ticket_code = ticket_code.to_s.strip
    end

    def call
      issuance = TicketIssuance.find_by(ticket_code: @ticket_code, issuance_method: "qr")
      raise InvalidCode if issuance.nil?

      issuance.with_lock do
        raise AlreadyCheckedIn if issuance.checked_in?

        issuance.update!(checked_in_at: Time.current)
      end
      issuance
    end
  end
end
