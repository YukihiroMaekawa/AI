# frozen_string_literal: true

require "rails_helper"

# HasLabels が has_label とあわせて定義する選択肢生成
# （<属性>_options）を固定する。定数ハッシュの順序どおり
# { value:, label: } の配列を返すこと、as: でラベル名を
# 変えた場合も選択肢メソッド名は属性名であることを確かめる。
RSpec.describe HasLabels do
  it "status_options は各モデルの STATUSES から生成される" do
    [ SupplierPaymentNotice, Order, PurchaseOrder, InboundSchedule, Inquiry,
      Stocktaking ].each do |model|
      expected = model::STATUSES.map { |value, label| { value: value, label: label } }
      expect(model.status_options).to eq(expected)
    end
  end

  it "status 以外の属性でも同じ形で生成される" do
    expect(Inquiry.category_options).to eq(
      Inquiry::CATEGORIES.map { |value, label| { value: value, label: label } }
    )
    expect(Order.payment_method_options).to eq(
      Order::PAYMENT_METHODS.map { |value, label| { value: value, label: label } }
    )
  end

  it "as: でラベル名を変えても選択肢メソッド名は属性名になる" do
    expect(ProductRegistry.packing_type_options).to eq(
      ProductRegistry::PACKING_TYPES.map { |value, label| { value: value, label: label } }
    )
    expect(InquiryMessage.sender_type_options).to eq(
      InquiryMessage::SENDER_TYPES.map { |value, label| { value: value, label: label } }
    )
  end
end
