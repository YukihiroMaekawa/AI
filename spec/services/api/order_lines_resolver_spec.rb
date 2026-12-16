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

  # 商品コード・販売用商品CD・SKU が異なる商品で、単位の取り違えを固定する。
  # 注文は販売用商品CD、入庫はSKUでだけ解決できる。
  context "with distinct product codes" do
    let!(:variant) do
      create_product_with_distinct_codes(code: "0001", sales_code: "0001-1", sku: "1111")
    end

    it "resolves order lines by sales_code, not by sku or product code" do
      lines, errors = Api::V1::OrderLinesResolver.call([ { sales_code: "0001-1", quantity: 2 } ])
      expect(lines).to eq([ { product_variant_id: variant.id, quantity: 2 } ])
      expect(errors).to be_empty

      %w[1111 0001].each do |wrong_code|
        lines, errors = Api::V1::OrderLinesResolver.call([ { sales_code: wrong_code, quantity: 2 } ])
        expect(lines).to be_empty
        expect(errors.first).to include("販売用商品CD「#{wrong_code}」が存在しません")
      end
    end

    it "resolves inbound lines by sku, not by sales_code or product code" do
      lines, errors = Api::V1::OrderLinesResolver.call([ { sku: "1111", quantity: 3 } ],
                                                       code_field: :sku)
      expect(lines).to eq([ { product_variant_id: variant.id, quantity: 3 } ])
      expect(errors).to be_empty

      %w[0001-1 0001].each do |wrong_code|
        lines, errors = Api::V1::OrderLinesResolver.call([ { sku: wrong_code, quantity: 3 } ],
                                                         code_field: :sku)
        expect(lines).to be_empty
        expect(errors.first).to include("SKU「#{wrong_code}」が存在しません")
      end
    end
  end
end
