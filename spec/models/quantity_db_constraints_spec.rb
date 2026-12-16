# frozen_string_literal: true

require "rails_helper"

# 在庫・明細の数量系カラムは、モデル検証を迂回する更新でも
# 負数・0・NULLが入らないようDB制約で担保する（在庫・お金はC2対象）。
RSpec.describe "quantity DB constraints" do
  def expect_check_violation
    expect { yield }.to raise_error(ActiveRecord::StatementInvalid)
  end

  it "rejects a negative stock quantity even when validations are skipped" do
    expect_check_violation { stocks(:a_001).update_columns(quantity: -1) }
  end

  it "rejects a negative allocated quantity on product_variant_stocks" do
    expect_check_violation { product_variant_stocks(:one).update_columns(allocated_quantity: -1) }
  end

  it "rejects a zero allocation quantity" do
    allocation = Allocation.create!(stock: stocks(:a_001), order_line: order_lines(:ord_001_line), quantity: 1)
    expect_check_violation { allocation.update_columns(quantity: 0) }
  end

  it "rejects a zero order line quantity" do
    expect_check_violation { order_lines(:ord_001_line).update_columns(quantity: 0) }
  end

  it "rejects a null stock quantity" do
    expect_check_violation { stocks(:a_001).update_columns(quantity: nil) }
  end

  it "rejects a volume_rate above the box capacity" do
    expect_check_violation { product_registries(:one).update_columns(volume_rate: 101) }
  end

  it "rejects an unknown tax_rate" do
    expect_check_violation { product_variants(:one).update_columns(tax_rate: 5) }
  end

  it "allows zero stock and unset optional values" do
    expect { stocks(:a_001).update_columns(quantity: 0, allocated_quantity: 0) }
      .not_to raise_error
    expect { product_registries(:one).update_columns(volume_rate: nil, low_stock_threshold: nil) }
      .not_to raise_error
    expect { product_variants(:one).update_columns(price: nil) }.not_to raise_error
  end
end
