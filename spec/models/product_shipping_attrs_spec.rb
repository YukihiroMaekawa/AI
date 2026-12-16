# frozen_string_literal: true

require "rails_helper"

# 商品戸籍の配送属性（メール便・クール便フラグ、容積率と1箱あたり個数）。
# SKU単位で持ち、商品特性から委譲で読める。
RSpec.describe ProductRegistry, "配送属性" do
  def build_variant(volume_rate: nil, mail: false, cool: false)
    code = "SHIP-#{SecureRandom.hex(2).upcase}"
    product = Product.new(code: code, name: "配送属性テスト")
    variant = product.product_variants.build(sales_code: code, sku: code)
    variant.build_product_registry(category: "テスト", weight_grams: 100, packing_type: "small",
                                   volume_rate: volume_rate, mail_delivery: mail,
                                   cool_delivery: cool)
    variant
  end

  it "units per box is derived from the volume rate" do
    expect(build_variant(volume_rate: 20).units_per_box).to eq(5)
    expect(build_variant(volume_rate: 100).units_per_box).to eq(1)
    expect(build_variant(volume_rate: 33).units_per_box).to eq(3)
    expect(build_variant(volume_rate: nil).units_per_box).to be_nil
  end

  it "delivery type is derived from the delivery flags" do
    expect(build_variant(mail: true).delivery_type).to eq("mail")
    expect(build_variant(cool: true).delivery_type).to eq("cool")
    expect(build_variant.delivery_type).to eq("normal")
  end

  it "volume rate must be between 1 and 100 when present" do
    expect(build_variant(volume_rate: nil).product.valid?).to be_truthy
    expect(build_variant(volume_rate: 1).product.valid?).to be_truthy
    expect(build_variant(volume_rate: 0).product.valid?).to be_falsey
    expect(build_variant(volume_rate: 101).product.valid?).to be_falsey
  end

  it "flags default to false and can be saved" do
    variant = build_variant(mail: true)
    expect(variant.product.save).to be_truthy
    expect(variant.reload.mail_delivery).to be_truthy
    expect(variant.cool_delivery).to be_falsey
  end

  # 両方付くと箱割りの配送種別判定でメール便が優先され、
  # クール便の要件が黙って消えるため排他にする
  it "mail and cool delivery cannot both be enabled" do
    variant = build_variant(mail: true, cool: true)

    expect(variant.product.valid?).to be_falsey
    expect(variant.product_registry.errors[:cool_delivery].join)
      .to include("メール便対応と同時には設定できません")
    expect(variant.product.save).to be_falsey
  end

  it "database check constraint also rejects both flags" do
    variant = build_variant(mail: true)
    variant.product.save!

    expect {
      variant.product_registry.update_columns(cool_delivery: true)
    }.to raise_error(ActiveRecord::StatementInvalid)
  end
end
