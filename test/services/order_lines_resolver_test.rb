# frozen_string_literal: true

require "test_helper"

# 注文APIの明細解決（Api::V1::OrderLinesResolver）の単体テスト。
# API経由ではパラメータの型が保証されるため、形式不正の入力はここで直接担保する。
class OrderLinesResolverTest < ActiveSupport::TestCase
  test "a non-hash line is reported as malformed and skipped" do
    lines, errors = Api::V1::OrderLinesResolver.call([ "bogus" ])

    assert_equal [], lines
    assert_equal [ "lines[0]: 形式が不正です" ], errors
  end

  test "a malformed line does not prevent valid lines from resolving" do
    lines, errors = Api::V1::OrderLinesResolver.call([
      "bogus",
      { product_code: "SKU-001", quantity: 2 }
    ])

    assert_equal [ { product_id: products(:one).id, quantity: 2 } ], lines
    assert_equal [ "lines[0]: 形式が不正です" ], errors
  end
end
