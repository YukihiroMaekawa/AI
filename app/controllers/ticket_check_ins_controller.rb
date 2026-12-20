# frozen_string_literal: true

class TicketCheckInsController < ApplicationController
  def index
    render inertia: "ticket_check_ins/index", props: {
      performances: Tickets::AttendanceCounts.call
    }
  end

  def check_in
    Tickets::CheckIn.call(ticket_code: params[:ticket_code])
    redirect_to ticket_check_ins_path, notice: "入場を記録しました"
  rescue Tickets::CheckIn::InvalidCode
    AuditContext.result_override = "failure"
    redirect_to ticket_check_ins_path, alert: "有効なQRコードではありません"
  rescue Tickets::CheckIn::AlreadyCheckedIn
    AuditContext.result_override = "failure"
    redirect_to ticket_check_ins_path, alert: "このチケットは入場済みです"
  end
end
