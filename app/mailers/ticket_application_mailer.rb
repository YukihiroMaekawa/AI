# frozen_string_literal: true

class TicketApplicationMailer < ApplicationMailer
  def result(application)
    @application = application
    @choice = application.winning_choice
    mail(to: application.customer.email, subject: result_subject)
  end

  def payment_reminder(application)
    @application = application
    @choice = application.winning_choice
    mail(to: application.customer.email, subject: "チケット代金のお支払い期限が近づいています")
  end

  private

  def result_subject
    @choice ? "チケット抽選結果のお知らせ（当選）" : "チケット抽選結果のお知らせ（落選）"
  end
end
