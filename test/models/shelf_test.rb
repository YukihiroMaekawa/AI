# frozen_string_literal: true

require "test_helper"

class ShelfTest < ActiveSupport::TestCase
  test "qr_payload contains warehouse, location and shelf codes" do
    assert_equal "SHELF1:MAIN:A001:001", shelves(:a001_001).qr_payload
    assert_equal "SHELF1:MAIN:A002:001", shelves(:a002_001).qr_payload
  end
end
