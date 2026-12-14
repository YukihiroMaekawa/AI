# frozen_string_literal: true

# AI会話をユーザー所有にする。既存会話は所有者が分からないため
# user_id は null のまま残し、誰の一覧にも出さない（fail-closed。
# 他人の質問文を管理者へ寄せて見せないため、移行で割り当てない）。
# 新規会話はモデル検証で所有者を必須にする。
class AddUserToAiConversations < ActiveRecord::Migration[8.1]
  def change
    add_reference :ai_conversations, :user, foreign_key: true, index: true
    add_index :ai_conversations, %i[user_id updated_at]
  end
end
