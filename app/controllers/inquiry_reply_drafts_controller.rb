# frozen_string_literal: true

# 問い合わせ返信の下書き生成（AI提案）。下書きは保存せずJSONで返し、
# 画面で人が確認・編集してから通常の発言追加で送信する。
# 生成は AiAssistant::InquiryReplyDraftGenerator が正で、ここは
# パラメータの受け渡しとエラーの変換だけ。APIキー未設定時は
# 生成を受け付けない（fail-closed）。
# 権限は問い合わせ画面の追加（発言追加と同じ扱い。ScreenCatalog）。
class InquiryReplyDraftsController < ApplicationController
  # POST /inquiries/:inquiry_id/reply_draft
  def create_draft
    inquiry = Inquiry.includes(:order, :inquiry_messages).find(params[:inquiry_id])
    draft = AiAssistant::InquiryReplyDraftGenerator.call(inquiry: inquiry)
    render json: { draft: draft }
  rescue AiAssistant::GeminiClient::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end
end
