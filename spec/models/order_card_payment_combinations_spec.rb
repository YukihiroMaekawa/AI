# frozen_string_literal: true

require "rails_helper"

# C2: カード決済の可否は 支払い方法 × 決済状態 × 注文ステータス ×
# 金額（未確定・最小金額未満・通常）の全組み合わせで固定する。
# 決済済み注文の保護（編集・削除・キャンセル不可）もここで固定する。
RSpec.describe "Order card payment combinations" do
  # 金額の種類 => [単価, 決済できるか（他条件が揃った場合）]
  AMOUNTS = {
    unpriced: [ nil, false ],
    below_minimum: [ 10, false ], # 税込11円 < 最小50円
    normal: [ 1000, true ]        # 税込1,100円
  }.freeze

  def build_order(order_number:, price:, **attrs)
    variant = create_product(code: "C2-#{order_number}", price: price, tax_rate: 10)
    create_order_with_line(order_number: order_number, product: variant, quantity: 1, **attrs)
  end

  it "card_payment_payable? covers every combination" do
    serial = 0
    %w[credit_card bank_transfer].each do |payment_method|
      %w[unpaid paid failed].each do |payment_status|
        %w[pending cancelled].each do |status|
          AMOUNTS.each do |amount_kind, (price, amount_ok)|
            serial += 1
            order = build_order(
              order_number: "ORD-C2-#{serial}", price: price,
              payment_method: payment_method, status: status
            )
            order.update_columns(payment_status: payment_status)

            expected = payment_method == "credit_card" && payment_status != "paid" &&
                       status != "cancelled" && amount_ok
            expect(order.card_payment_payable?).to eq(expected),
              "#{payment_method}/#{payment_status}/#{status}/#{amount_kind} は #{expected} のはず"
            expect(order.card_payment_unpayable_reason.nil?).to eq(expected)
          end
        end
      end
    end
  end

  it "card_payment_status_label is 対象外 for non-credit-card methods" do
    order = build_order(order_number: "ORD-C2-L1", price: 1000, payment_method: "bank_transfer")
    expect(order.card_payment_status_label).to eq("対象外")

    order = build_order(order_number: "ORD-C2-L2", price: 1000)
    expect(order.card_payment_status_label).to eq("未決済")
    order.update!(payment_status: :failed)
    expect(order.card_payment_status_label).to eq("決済失敗")
    order.update!(payment_status: :paid)
    expect(order.card_payment_status_label).to eq("決済済み")
  end

  it "paid orders cannot be edited, deleted, or cancelled" do
    order = build_order(order_number: "ORD-C2-P1", price: 1000)
    order.update!(payment_status: :paid, paid_amount: 1100, paid_at: Time.current)

    expect(order.editable?).to be(false)
    expect(order.deletable?).to be(false)
    expect(order.cancel!).to be(false)
    expect(order.reload.status).to eq("pending")
    expect {
      order.update_with_lines({ recipient_name: "変更" },
                              [ { product_variant_id: order.order_lines.first.product_variant_id,
                                  quantity: 1 } ])
    }.to raise_error(ActiveRecord::RecordInvalid)
    expect(order.update(payment_method: "bank_transfer")).to be(false)
  end

  it "editing lines or payment terms clears a stale checkout session" do
    order = build_order(order_number: "ORD-C2-S1", price: 1000)
    order.update!(stripe_checkout_session_id: "cs_test_stale")

    order.update_with_lines({},
                            [ { product_variant_id: order.order_lines.first.product_variant_id,
                                quantity: 2 } ])
    expect(order.reload.stripe_checkout_session_id).to be_nil
    expect(order.payment_status).to eq("unpaid")

    order.update!(stripe_checkout_session_id: "cs_test_stale2", payment_status: :failed)
    order.update!(payment_method: "bank_transfer")
    expect(order.reload.stripe_checkout_session_id).to be_nil
    expect(order.payment_status).to eq("unpaid")
  end
end
