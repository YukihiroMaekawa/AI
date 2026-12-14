# frozen_string_literal: true

require "rails_helper"

# AI操作提案の排他テスト。実行と却下が競合しても、処理済みの提案の
# 状態が「失敗／却下／実行済み」に上書きされないことを確認する。
# 競合は「古い pending を読み込んだままの別インスタンス」で再現する
# （二重クリックや別タブからの同時操作で起きる状態）。
RSpec.describe "AI operation proposal locking" do
  def create_allocation_proposal(suffix)
    stocked = create_stocked_product(code: "AI-LOCK#{suffix}", quantity: 5)
    order = create_order_with_line(order_number: "ORD-AI-LOCK#{suffix}",
                                   product: stocked[:product], quantity: 1)
    message = AiConversation.create!(title: "t", user: ai_admin).ai_messages
                            .create!(role: "assistant", body: "提案します")
    proposal = message.ai_operation_proposals.create!(
      kind: "allocate_order", order_number: order.order_number,
      warehouse_code: stocked[:warehouse].code, summary: "引当"
    )
    [ proposal, order ]
  end

  it "does not overwrite an executed proposal when a stale copy executes again" do
    proposal, order = create_allocation_proposal(1)
    stale = AiOperationProposal.find(proposal.id)

    AiAssistant::OperationExecutor.new(proposal, user: ai_admin).call
    expect(proposal.reload.status).to eq("executed")

    expect { AiAssistant::OperationExecutor.new(stale, user: ai_admin).call }
      .to raise_error(AiAssistant::OperationExecutor::InvalidOperation, /既に処理/)
    expect(proposal.reload.status).to eq("executed")
    expect(order.reload.status).to eq("allocated")
  end

  it "does not execute a proposal that was rejected by another request" do
    proposal, order = create_allocation_proposal(2)
    stale = AiOperationProposal.find(proposal.id)

    expect(proposal.reject!).to be(true)

    expect { AiAssistant::OperationExecutor.new(stale, user: ai_admin).call }
      .to raise_error(AiAssistant::OperationExecutor::InvalidOperation, /既に処理/)
    expect(proposal.reload.status).to eq("rejected")
    expect(order.reload.status).to eq("pending")
  end

  it "does not overwrite an executed proposal when a stale copy rejects it" do
    proposal, = create_allocation_proposal(3)
    stale = AiOperationProposal.find(proposal.id)

    AiAssistant::OperationExecutor.new(proposal, user: ai_admin).call

    expect(stale.reject!).to be(false)
    expect(proposal.reload.status).to eq("executed")
  end

  it "rejects a pending proposal only once" do
    proposal, = create_allocation_proposal(4)
    stale = AiOperationProposal.find(proposal.id)

    expect(proposal.reject!).to be(true)
    expect(stale.reject!).to be(false)
    expect(proposal.reload.status).to eq("rejected")
    expect(proposal.result_message).to eq("提案を却下しました")
  end
end
