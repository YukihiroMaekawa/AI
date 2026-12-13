# frozen_string_literal: true

# AIアシスタント照会チャットの1発言。role は user（質問）/ assistant（回答）。
# 回答生成に失敗した場合も、質問と失敗理由を残して履歴を壊さない。
# 監査ログには操作の事実だけを残し、本文は変更前後の値に含めない。
class AiMessage < ApplicationRecord
  include AuditLoggable

  audit_excluded_attributes %i[body error_message tool_names attachments]

  ROLES = %w[user assistant].freeze

  belongs_to :ai_conversation
  has_many :ai_operation_proposals, dependent: :destroy, inverse_of: :ai_message

  validates :role, presence: true, inclusion: { in: ROLES }
  validates :body, presence: true

  def user?
    role == "user"
  end
end
