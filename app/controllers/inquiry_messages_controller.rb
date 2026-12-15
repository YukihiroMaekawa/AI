# frozen_string_literal: true

# 問い合わせスレッドへの発言追加（チャット形式）。
# 問い合わせ元・対応者のどちらからの発言かを選択して記録する。
class InquiryMessagesController < ApplicationController
  # フォーム項目の正。wrap_parameters の include と permit で共用する
  FORM_FIELDS = %i[sender_type body].freeze

  wrap_parameters :inquiry_message, include: FORM_FIELDS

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
    params.require(:inquiry_message).permit(*FORM_FIELDS)
  end
end
