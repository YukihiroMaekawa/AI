# frozen_string_literal: true

require "rails_helper"

RSpec.describe "AI assistant enhancement" do
  describe "new inquiry tools" do
    it "customer_mails summarizes campaigns without body or addresses" do
      customer = customers(:cus_one)
      campaign = CustomerMailCampaign.new(subject: "お得情報", body: "本文です")
      campaign.customer_mail_deliveries.build(
        customer: customer, email: "a@example.com", status: "sent", sent_at: Time.current
      )
      campaign.save!

      result = AiAssistant::Tools.execute("customer_mails", {}, user: ai_admin)

      row = result[:campaigns].find { |entry| entry[:id] == campaign.id }
      expect(row).to include(subject: "お得情報", recipients_count: 1, sent_count: 1)
      expect(result.to_s).not_to include("本文です", "a@example.com")
      expect(result[:chart][:values]).to include(1)
    end

    it "customer_ranks returns distribution and chart" do
      result = AiAssistant::Tools.execute("customer_ranks", {}, user: ai_admin)

      expect(result[:distribution].map { |row| row[:rank] }).to eq([ 1, 2, 3, 4, 5 ])
      expect(result[:distribution].sum { |row| row[:customers_count] })
        .to eq(result[:customer_count])
      expect(result[:chart][:labels]).to eq(%w[ランク1 ランク2 ランク3 ランク4 ランク5])
    end

    it "coupons lists coupons with usage counts and no personal data" do
      product = create_product(code: "AI-CPN", name: "クーポン商品", category: "クーポン",
                                weight_grams: 1, packing_type: "small", price: 0,
                                tax_rate: 10, coupon: true)
      coupon = Coupon.create!(code: "AI-CPN-1", name: "AIクーポン", discount_type: "fixed",
                              discount_value: 500, starts_on: Time.zone.today - 1,
                              all_customers: false)
      CouponCustomer.create!(coupon: coupon, customer: customers(:cus_one))
      ProductVariantCoupon.create!(product_variant: product, coupon: coupon)

      result = AiAssistant::Tools.execute("coupons", { "keyword" => "AI-CPN" }, user: ai_admin)

      row = result[:coupons].sole
      expect(row).to include(code: "AI-CPN-1", discount_label: "500円引き",
                             status_label: "利用可能", usage_count: 0)
      expect(row[:customer_codes]).to eq([ "CUS-001" ])
      expect(row[:sales_codes]).to eq([ "AI-CPN" ])
      expect(result.to_s).not_to include(customers(:cus_one).email)
    end

    it "sales_summary attaches a chart and a table" do
      product = create_stocked_product(code: "AI-SALE", quantity: 5, price: 1_000)[:product]
      order = create_order_with_line(order_number: "ORD-AI-SALE", product: product, quantity: 2)
      SalesRecord.create!(kind: "sale", order: order, order_line: order.order_lines.first,
                          order_number: order.order_number, customer: order.customer,
                          product_variant: product, product_code: product.product_code, sales_code: product.sales_code, sku: product.sku,
                          product_name: product.product_name, quantity: 2, unit_price: 1_000,
                          tax_rate: 10, amount_excluding_tax: 2_000, tax_amount: 200,
                          amount_including_tax: 2_200, sale_date: Time.zone.today)

      result = AiAssistant::Tools.execute("sales_summary", {}, user: ai_admin)

      expect(result[:chart]).to include(type: "bar", unit: "円")
      expect(result[:chart][:values]).to include(2_200)
      expect(result[:table][:columns]).to eq(%w[区分 数量 税抜 税額 税込])
    end
  end

  describe "manual_search" do
    it "finds the returns chapter for a how-to question" do
      result = AiAssistant::Tools.execute("manual_search", { "query" => "返品" }, user: ai_admin)

      expect(result[:sections]).not_to be_empty
      expect(result[:sections].first[:title]).to include("返品")
    end

    it "covers the inbound-to-shipping use cases" do
      %w[入庫 引当 箱割り 検品 出庫].each do |keyword|
        result = AiAssistant::Tools.execute("manual_search", { "query" => keyword }, user: ai_admin)
        expect(result[:sections]).not_to be_empty, keyword
      end
    end

    it "returns an error without a query" do
      expect(AiAssistant::Tools.execute("manual_search", {}, user: ai_admin)[:error]).to be_present
    end

    it "returns no sections for an unrelated query" do
      result = AiAssistant::Tools.execute("manual_search", { "query" => "zzzqqq" }, user: ai_admin)

      expect(result[:sections]).to eq([])
    end
  end

  describe "propose_operation and OperationExecutor" do
    def create_proposal(kind:, order_number:, warehouse_code: nil)
      message = AiConversation.create!(title: "t", user: ai_admin).ai_messages
                              .create!(role: "assistant", body: "提案します")
      message.ai_operation_proposals.create!(
        kind: kind, order_number: order_number, warehouse_code: warehouse_code,
        summary: "提案"
      )
    end

    it "proposes allocation without executing it" do
      stocked = create_stocked_product(code: "AI-OP1", quantity: 5)
      create_order_with_line(order_number: "ORD-AI-OP1", product: stocked[:product], quantity: 1)

      result = AiAssistant::Tools.execute(
        "propose_operation",
        { "kind" => "allocate_order", "order_number" => "ORD-AI-OP1",
          "warehouse_code" => stocked[:warehouse].code }, user: ai_admin
      )

      expect(result[:proposal]).to include(kind: "allocate_order", order_number: "ORD-AI-OP1")
      expect(Order.find_by(order_number: "ORD-AI-OP1").status).to eq("pending")
    end

    it "refuses dangerous or unknown operations" do
      %w[delete_order ship_order cancel_order].each do |kind|
        result = AiAssistant::Tools.execute(
          "propose_operation", { "kind" => kind, "order_number" => "ORD-1" }, user: ai_admin)
        expect(result[:error]).to include("提案できない操作"), kind
      end
    end

    it "executes a confirmed allocation proposal exactly once" do
      stocked = create_stocked_product(code: "AI-OP2", quantity: 5)
      create_order_with_line(order_number: "ORD-AI-OP2", product: stocked[:product], quantity: 2)
      proposal = create_proposal(kind: "allocate_order", order_number: "ORD-AI-OP2",
                                 warehouse_code: stocked[:warehouse].code)

      AiAssistant::OperationExecutor.new(proposal, user: ai_admin).call

      expect(proposal.reload.status).to eq("executed")
      expect(Order.find_by(order_number: "ORD-AI-OP2").status).to eq("allocated")
      expect { AiAssistant::OperationExecutor.new(proposal, user: ai_admin).call }
        .to raise_error(AiAssistant::OperationExecutor::InvalidOperation)
    end

    it "does not execute when the order state changed after the proposal" do
      stocked = create_stocked_product(code: "AI-OP3", quantity: 5)
      order = create_order_with_line(order_number: "ORD-AI-OP3",
                                     product: stocked[:product], quantity: 1)
      proposal = create_proposal(kind: "allocate_order", order_number: "ORD-AI-OP3",
                                 warehouse_code: stocked[:warehouse].code)
      Orders::OrderAllocator::Allocate.new(order, warehouse: stocked[:warehouse]).call

      expect { AiAssistant::OperationExecutor.new(proposal, user: ai_admin).call }
        .to raise_error(AiAssistant::OperationExecutor::InvalidOperation)
      expect(proposal.reload.status).to eq("failed")
    end

    it "packs and unpacks through proposals" do
      stocked = create_stocked_product(code: "AI-OP4", quantity: 5)
      order = create_allocated_order(order_number: "ORD-AI-OP4",
                                     product: stocked[:product], quantity: 1,
                                     warehouse: stocked[:warehouse])

      AiAssistant::OperationExecutor.new(
        create_proposal(kind: "pack_order", order_number: "ORD-AI-OP4"), user: ai_admin)
      .call
      expect(order.reload.status).to eq("packed")

      AiAssistant::OperationExecutor.new(
        create_proposal(kind: "unpack_order", order_number: "ORD-AI-OP4"), user: ai_admin)
      .call
      expect(order.reload.status).to eq("allocated")
    end

    it "releases an allocation through a proposal" do
      stocked = create_stocked_product(code: "AI-OP5", quantity: 5)
      order = create_allocated_order(order_number: "ORD-AI-OP5",
                                     product: stocked[:product], quantity: 1,
                                     warehouse: stocked[:warehouse])

      AiAssistant::OperationExecutor.new(
        create_proposal(kind: "release_allocation", order_number: "ORD-AI-OP5"), user: ai_admin)
      .call

      expect(order.reload.status).to eq("pending")
    end

    it "fails the proposal when stock is insufficient at execution" do
      stocked = create_stocked_product(code: "AI-OP6", quantity: 1)
      create_order_with_line(order_number: "ORD-AI-OP6", product: stocked[:product], quantity: 5)
      proposal = create_proposal(kind: "allocate_order", order_number: "ORD-AI-OP6",
                                 warehouse_code: stocked[:warehouse].code)

      expect { AiAssistant::OperationExecutor.new(proposal, user: ai_admin).call }
        .to raise_error(AiAssistant::OperationExecutor::InvalidOperation)
      expect(proposal.reload.status).to eq("failed")
      expect(Order.find_by(order_number: "ORD-AI-OP6").status).to eq("pending")
    end

    it "requires a warehouse code when several warehouses exist" do
      stocked = create_stocked_product(code: "AI-OP7", quantity: 5)
      create_order_with_line(order_number: "ORD-AI-OP7", product: stocked[:product], quantity: 1)

      result = AiAssistant::Tools.execute(
        "propose_operation",
        { "kind" => "allocate_order", "order_number" => "ORD-AI-OP7" }, user: ai_admin)

      expect(result[:error]).to include("倉庫を指定")
    end
  end

  describe "empty results" do
    it "customer_mails and sales_summary omit charts when there is no data" do
      expect(AiAssistant::Tools.execute("customer_mails", {}, user: ai_admin)[:chart]).to be_nil
      sales = AiAssistant::Tools.execute("sales_summary",
                                         { "from" => "2020-01-01", "to" => "2020-01-31" }, user: ai_admin)
      expect(sales[:chart]).to be_nil
      expect(sales[:table]).to be_nil
    end

    it "propose_operation errors for a missing order" do
      result = AiAssistant::Tools.execute(
        "propose_operation",
        { "kind" => "pack_order", "order_number" => "ORD-MISSING" }, user: ai_admin)

      expect(result[:error]).to include("見つかりません")
    end
  end

  describe AiAssistant::Alerts do
    it "alerts about overdue orders and low stock with a suggested question" do
      product = create_stocked_product(code: "AI-AL1", quantity: 0,
                                       low_stock_threshold: 5)[:product]
      create_order_with_line(order_number: "ORD-AI-AL1", product: product, quantity: 1,
                             delivery_date: Time.zone.today - 1)

      alerts = described_class.call(ai_admin)

      expect(alerts.map { |alert| alert[:title] }.join).to include("配送予定日を過ぎた注文")
      expect(alerts.map { |alert| alert[:title] }.join).to include("在庫下限数")
      expect(alerts).to all(include(:suggested_question))
      expect(alerts.map { |alert| alert[:color] }).to all(be_in(%w[red yellow]))
    end

    it "alerts about shortages, expiring lots and expiring points" do
      batch = BatchRun.create!(kind: "shortage_simulation", status: "completed")
      ShortageSimulationRun.create!(batch_run: batch, trigger: "manual",
                                    shortage_count: 2, executed_at: Time.current)
      stocked = create_stocked_product(code: "AI-AL2", quantity: 3)
      stocked[:stock].update!(expiry_date: Time.zone.today + 2)
      PointLot.create!(customer: customers(:cus_one), source_kind: "earned",
                       granted_points: 100, remaining_points: 100,
                       expires_on: Time.zone.today + 3)

      titles = described_class.call(ai_admin).map { |alert| alert[:title] }.join

      expect(titles).to include("欠品の恐れがある注文が2件")
      expect(titles).to include("賞味期限が近い")
      expect(titles).to include("期限が近いポイントが合計100pt")
    end
  end

  describe AiAssistant::Responder do
    it "collects chart attachments and operation proposals from tool results" do
      conversation = AiConversation.create!(title: "t", user: ai_admin)
      conversation.ai_messages.create!(role: "user", body: "売上と引当をお願い")
      client = instance_double(AiAssistant::GeminiClient)
      allow(client).to receive(:generate_content).and_return(
        { "candidates" => [ { "content" => { "role" => "model", "parts" => [
          { "functionCall" => { "name" => "sales_summary", "args" => {} } },
          { "functionCall" => { "name" => "propose_operation",
                                "args" => { "kind" => "allocate_order",
                                            "order_number" => "ORD-X" } } }
        ] } } ] },
        { "candidates" => [ { "content" => { "role" => "model",
                                             "parts" => [ { "text" => "提案しました" } ] } } ] }
      )
      tools = class_double(AiAssistant::Tools, definitions: [])
      allow(tools).to receive(:execute).with("sales_summary", {}, user: ai_admin)
                                       .and_return(chart: { type: "bar", title: "売上" },
                                                   table: { title: "内訳" })
      allow(tools).to receive(:execute).with("propose_operation", anything, user: ai_admin)
                                       .and_return(proposal: { kind: "allocate_order",
                                                               order_number: "ORD-X",
                                                               summary: "引当" })

      result = described_class.new(user: ai_admin, client: client, tools: tools).call(conversation)

      expect(result[:attachments]["charts"].size).to eq(1)
      expect(result[:attachments]["tables"].size).to eq(1)
      expect(result[:proposals]).to eq([ { kind: "allocate_order", order_number: "ORD-X",
                                           summary: "引当" } ])
    end
  end
end
