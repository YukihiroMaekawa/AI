# frozen_string_literal: true

require "rails_helper"

# 注文APIの明細解決（Api::V1::OrderLinesResolver）の単体テスト。
# API経由ではパラメータの型が保証されるため、形式不正の入力はここで直接担保する。
RSpec.describe Api::V1::OrderLinesResolver do
  it "a non-hash line is reported as malformed and skipped" do
    lines, errors = Api::V1::OrderLinesResolver.call([ "bogus" ])

    expect(lines).to eq([])
    expect(errors).to eq([ "lines[0]: 形式が不正です" ])
  end

  it "a malformed line does not prevent valid lines from resolving" do
    lines, errors = Api::V1::OrderLinesResolver.call([
      "bogus",
      { sales_code: "SKU-001", quantity: 2 }
    ])

    expect(lines).to eq([ { product_variant_id: product_variants(:one).id, quantity: 2 } ])
    expect(errors).to eq([ "lines[0]: 形式が不正です" ])
  end
end
