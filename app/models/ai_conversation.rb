# frozen_string_literal: true

# AIアシスタント照会チャットの会話。質問と回答は AiMessage に残り、
# 後から見返したり続きを聞いたりできる。認証がないため利用者区別はしない。
# 監査ログには操作の事実だけを残し、タイトル（質問文）は
# 変更前後の値に含めない。
class AiConversation < ApplicationRecord
  include AuditLoggable

  audit_excluded_attributes %i[title]

  TITLE_LIMIT = 60

  has_many :ai_messages, -> { order(:id) }, dependent: :destroy, inverse_of: :ai_conversation

  validates :title, presence: true

  scope :recent, -> { order(updated_at: :desc, id: :desc) }

  # 最初の質問からタイトルを作る
  def self.title_from(question)
    question.to_s.strip.truncate(TITLE_LIMIT)
  end
end
