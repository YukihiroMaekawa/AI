# frozen_string_literal: true

# 問い合わせスレッドの1発言。sender_type は customer（問い合わせ元）/
# staff（対応者）。監査ログには操作の事実だけを残し、本文は
# 変更前後の値に含めない（AiMessage と同じ扱い）。
class InquiryMessage < ApplicationRecord
  include AuditLoggable
  include HasLabels

  audit_excluded_attributes %i[body]

  has_label :sender_type, as: :sender

  belongs_to :inquiry, touch: true

  SENDER_TYPES = {
    "customer" => "問い合わせ元",
    "staff" => "対応者"
  }.freeze

  enum :sender_type, { customer: "customer", staff: "staff" }, validate: true

  validates :body, presence: true

  def self.sender_type_options
    SENDER_TYPES.map { |value, label| { value: value, label: label } }
  end
end
