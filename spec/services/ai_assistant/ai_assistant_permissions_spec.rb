# frozen_string_literal: true

require "rails_helper"

# AIアシスタントが画面権限を迂回しないことの検証。
# ツール・操作提案・能動通知・サジェストは画面権限で出し分ける。
RSpec.describe "AI assistant permissions" do
  let(:ai_only) { ai_user_with_screens(%w[ai_assistant], email: "ai-only@example.com") }

  it "only offers tools for screens the user can access" do
    names = AiAssistant::Tools.definitions(ai_only).map { |d| d[:name] }

    expect(names).to eq(%w[manual_search])
  end

  it "offers every tool to an admin" do
    names = AiAssistant::Tools.definitions(ai_admin).map { |d| d[:name] }

    expect(names.size).to eq(AiAssistant::Tools::SCREEN_KEYS.size)
  end

  it "refuses to execute a tool without the screen permission" do
    result = AiAssistant::Tools.execute("customers", {}, user: ai_only)

    expect(result[:error]).to include("権限")
    expect(result).not_to have_key(:customers)
  end

  it "refuses every tool without a user" do
    expect(AiAssistant::Tools.definitions(nil)).to eq([])
    expect(AiAssistant::Tools.execute("manual_search", { "query" => "返品" }, user: nil)[:error])
      .to include("権限")
  end

  it "maps every tool to a screen key" do
    expect(AiAssistant::Tools::SCREEN_KEYS.keys.map { |tool| tool.definition[:name] })
      .to all(be_present)
    AiAssistant::Tools::SCREEN_KEYS.each_value do |keys|
      expect(keys).to all(satisfy { |key| ScreenCatalog.key?(key) })
    end
  end

  it "refuses to propose an operation without the screen permission" do
    stocked = create_stocked_product(code: "AI-PERM1", quantity: 5)
    create_order_with_line(order_number: "ORD-AI-PERM1", product: stocked[:product], quantity: 1)
    packer = ai_user_with_screens(%w[ai_assistant packings], email: "ai-packer@example.com")

    result = AiAssistant::Tools.execute(
      "propose_operation",
      { "kind" => "allocate_order", "order_number" => "ORD-AI-PERM1",
        "warehouse_code" => stocked[:warehouse].code },
      user: packer
    )

    expect(result[:error]).to include("権限")
    expect(result).not_to have_key(:proposal)
  end

  it "refuses to execute a proposal without the screen permission and keeps it pending" do
    stocked = create_stocked_product(code: "AI-PERM2", quantity: 5)
    create_order_with_line(order_number: "ORD-AI-PERM2", product: stocked[:product], quantity: 1)
    message = AiConversation.create!(title: "t", user: ai_admin).ai_messages
                            .create!(role: "assistant", body: "提案します")
    proposal = message.ai_operation_proposals.create!(
      kind: "allocate_order", order_number: "ORD-AI-PERM2",
      warehouse_code: stocked[:warehouse].code, summary: "引当"
    )

    expect {
      AiAssistant::OperationExecutor.new(proposal, user: ai_only).call
    }.to raise_error(AiAssistant::OperationExecutor::InvalidOperation, /権限/)
    expect(proposal.reload.status).to eq("pending")
    expect(Order.find_by(order_number: "ORD-AI-PERM2").status).to eq("pending")
  end

  it "filters alerts and suggestions by screen permission" do
    product = create_stocked_product(code: "AI-PERM3", quantity: 0,
                                     low_stock_threshold: 5)[:product]
    create_order_with_line(order_number: "ORD-AI-PERM3", product: product, quantity: 1,
                           delivery_date: Time.zone.today - 1)

    expect(AiAssistant::Alerts.call(ai_only)).to eq([])
    expect(AiAssistant::Alerts.call(ai_admin)).not_to be_empty
    expect(AiAssistant::Suggestions.call(ai_only))
      .to eq([ "返品の手順を教えて", "入庫から出庫までの流れを教えて" ])
    expect(AiAssistant::Suggestions.call(ai_admin).size).to eq(8)
  end
end
