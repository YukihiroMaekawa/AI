# frozen_string_literal: true

# AIアシスタント照会チャットの会話。質問と回答は AiMessage に残り、
# 後から見返したり続きを聞いたりできる。会話はユーザー所有で、
# 本人の会話だけ一覧・閲覧・削除できる。所有者の無い既存会話は
# 誰にも見せない（移行前の共有会話を他人に見せないため）。
# 監査ログには操作の事実だけを残し、タイトル（質問文）は
# 変更前後の値に含めない。
class AiConversation < ApplicationRecord
  include AuditLoggable

  audit_excluded_attributes %i[title]

  TITLE_LIMIT = 60

  belongs_to :user, optional: true

  has_many :ai_messages, -> { order(:id) }, dependent: :destroy, inverse_of: :ai_conversation

  validates :title, presence: true
  # 新規会話は所有者必須（既存の所有者なし会話の更新・削除は妨げない）
  validates :user, presence: true, on: :create

  scope :recent, -> { order(updated_at: :desc, id: :desc) }

  # 最初の質問からタイトルを作る
  def self.title_from(question)
    question.to_s.strip.truncate(TITLE_LIMIT)
  end
end
