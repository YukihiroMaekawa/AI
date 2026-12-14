# frozen_string_literal: true

# AIアシスタントのメッセージ（操作提案を含む）の表示整形。
# 提案の操作可否はサーバー側の判定結果（pending）を渡す。
class AiMessageSerializer
  def initialize(message)
    @message = message
  end

  def base
    {
      id: @message.id,
      role: @message.role,
      body: @message.body,
      error_message: @message.error_message,
      tool_names: @message.tool_names,
      attachments: @message.attachments,
      proposals: @message.ai_operation_proposals.map { |proposal| serialize_proposal(proposal) },
      created_at: @message.created_at.iso8601
    }
  end

  private

  def serialize_proposal(proposal)
    {
      id: proposal.id,
      kind_label: proposal.kind_label,
      summary: proposal.summary,
      status: proposal.status,
      status_label: proposal.status_label,
      pending: proposal.pending?,
      result_message: proposal.result_message
    }
  end
end
