# frozen_string_literal: true

# 問い合わせ返信の下書き生成。問い合わせの内容と関連注文の事実を
# サーバー側でJSONに確定させ、Geminiにはその事実に基づく返信文案の
# 文章化だけを任せる（LLMにSQLは書かせない）。
# 下書きは保存せず提案として返すだけ。送信は人が確認・編集してから
# 通常の発言追加で行う（自動送信はしない）。
# 連絡先・配送先住所・電話番号は含めない。件名・氏名・発言本文は
# 下書き作成に必要なため含める（監査ログには残さない）。
# APIキー未設定時は GeminiClient のエラーで止まる（fail-closed）。
class AiAssistant::InquiryReplyDraftGenerator
# 直近のやり取りだけを渡す（古い発言で入力を膨らませない）
MESSAGE_LIMIT = 20

SYSTEM_INSTRUCTION = <<~TEXT
あなたは注文管理システムの問い合わせ対応担当者です。
入力JSONの問い合わせ内容と注文情報だけを根拠に、問い合わせ元への
返信文案を日本語で丁寧に書いてください。
JSONに無い事実（配送日時・返金や補償の約束・原因の断定など）を
推測で書かないでください。確認が必要な事項はと書いて
担当者が埋められる形にしてください。
挨拶、問い合わせへのお礼、状況の説明、次の対応の案内、締めの
構成にし、返信文案だけを出力してください（前置きや説明は不要です）。
TEXT

def self.call(inquiry:, client: AiAssistant::GeminiClient.new)
new(inquiry: inquiry, client: client).call
end

def initialize(inquiry:, client:)
@inquiry = inquiry
@client = client
end

def call
response = @client.generate_content(
contents: [ { role: "user", parts: [ { text: prompt } ] } ],
system_instruction: SYSTEM_INSTRUCTION,
tools: []
)
draft = response.dig("candidates", 0, "content", "parts")
&.filter_map { |part| part["text"] }
&.join("\n")
&.strip
return draft if draft.present?

raise AiAssistant::GeminiClient::Error.new(
:empty_response, "Gemini から返信の下書きが返りませんでした。時間をおいて再度お試しください"
)
end

private

def prompt
<<~TEXT
次の問い合わせへの返信文案を作成してください。

#{JSON.pretty_generate(facts)}
TEXT
end

# Geminiへ渡す事実。連絡先・配送先住所・電話番号は含めない
def facts
{
subject: @inquiry.subject,
category_label: @inquiry.category_label,
status_label: @inquiry.status_label,
customer_name: @inquiry.customer_name,
received_at: @inquiry.created_at&.iso8601,
messages: recent_messages,
order: order_facts
}
end

def recent_messages
@inquiry.inquiry_messages.last(MESSAGE_LIMIT).map do |message|
{
sender_label: message.sender_label,
body: message.body,
created_at: message.created_at&.iso8601
}
end
end

def order_facts
order = @inquiry.order
return nil unless order

{
order_number: order.order_number,
status_label: order.status_label,
delivery_date: order.delivery_date&.iso8601,
carrier_label: order.carrier_label,
payment_method_label: order.payment_method_label,
payment_status_label: order.card_payment_status_label,
total_amount: order.total_amount,
lines: order.order_lines.map do |line|
{ product_name: line.product_variant.product_name, quantity: line.quantity }
end
}
end
end
