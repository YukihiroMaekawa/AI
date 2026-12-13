# frozen_string_literal: true

# 問い合わせスレッドへの発言追加（チャット形式）。
# 問い合わせ元・対応者のどちらからの発言かを選択して記録する。
class InquiryMessagesController < ApplicationController
  wrap_parameters :inquiry_message, include: [ :sender_type, :body ]

  def create
    inquiry = Inquiry.find(params[:inquiry_id])
    message = inquiry.inquiry_messages.build(message_params)
    if message.save
      redirect_to inquiry_path(inquiry)
    else
      redirect_with_errors(inquiry_path(inquiry), message)
    end
  end

  private

  def message_params
    params.require(:inquiry_message).permit(:sender_type, :body)
  end
end
