# frozen_string_literal: true

require "test_helper"

# 商品マスターの配送属性（メール便・クール便フラグ、容積率と箱数計算）
class ProductShippingAttrsTest < ActiveSupport::TestCase
  def build_product(volume_rate: nil, mail: false, cool: false)
    Product.new(code: "SHIP-#{SecureRandom.hex(2).upcase}", name: "配送属性テスト", category: "テスト",
                weight_grams: 100, packing_type: "small",
                volume_rate: volume_rate, mail_delivery: mail, cool_delivery: cool)
  end

  test "units per box is derived from the volume rate" do
    assert_equal 5, build_product(volume_rate: 20).units_per_box
    assert_equal 1, build_product(volume_rate: 100).units_per_box
    assert_equal 3, build_product(volume_rate: 33).units_per_box
    assert_nil build_product(volume_rate: nil).units_per_box
  end

  test "boxes required rounds up by total volume" do
    product = build_product(volume_rate: 20)
    assert_equal 1, product.boxes_required(5)  # 5個×20 = 100 → 1箱
    assert_equal 2, product.boxes_required(6)  # 6個×20 = 120 → 2箱
    assert_equal 3, product.boxes_required(11) # 11個×20 = 220 → 3箱
    assert_nil build_product(volume_rate: nil).boxes_required(10)
  end

  test "volume rate must be between 1 and 100 when present" do
    assert build_product(volume_rate: nil).valid?
    assert build_product(volume_rate: 1).valid?
    assert_not build_product(volume_rate: 0).valid?
    assert_not build_product(volume_rate: 101).valid?
  end

  test "flags default to false and can be saved" do
    product = build_product(mail: true, cool: true)
    assert product.save
    assert product.reload.mail_delivery
    assert product.cool_delivery
  end
end
