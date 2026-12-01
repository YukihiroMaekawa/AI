# frozen_string_literal: true

require "rails_helper"

# 商品マスターの配送属性（メール便・クール便フラグ、容積率と1箱あたり個数）
RSpec.describe Product do
  def build_product(volume_rate: nil, mail: false, cool: false)
    Product.new(code: "SHIP-#{SecureRandom.hex(2).upcase}", name: "配送属性テスト", category: "テスト",
                weight_grams: 100, packing_type: "small",
                volume_rate: volume_rate, mail_delivery: mail, cool_delivery: cool)
  end

  it "units per box is derived from the volume rate" do
    expect(build_product(volume_rate: 20).units_per_box).to eq(5)
    expect(build_product(volume_rate: 100).units_per_box).to eq(1)
    expect(build_product(volume_rate: 33).units_per_box).to eq(3)
    expect(build_product(volume_rate: nil).units_per_box).to be_nil
  end

  it "delivery type is derived from the delivery flags" do
    expect(build_product(mail: true).delivery_type).to eq("mail")
    expect(build_product(cool: true).delivery_type).to eq("cool")
    expect(build_product.delivery_type).to eq("normal")
  end

  it "volume rate must be between 1 and 100 when present" do
    expect(build_product(volume_rate: nil).valid?).to be_truthy
    expect(build_product(volume_rate: 1).valid?).to be_truthy
    expect(build_product(volume_rate: 0).valid?).to be_falsey
    expect(build_product(volume_rate: 101).valid?).to be_falsey
  end

  it "flags default to false and can be saved" do
    product = build_product(mail: true, cool: true)
    expect(product.save).to be_truthy
    expect(product.reload.mail_delivery).to be_truthy
    expect(product.cool_delivery).to be_truthy
  end
end
