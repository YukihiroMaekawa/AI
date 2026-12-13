# frozen_string_literal: true

require "rails_helper"

# 追跡リンク生成そのものの検証は DB不要ユニット層
# （spec/unit/carrier_tracking_spec.rb）に置いている。
# ここでは Order モデルとの突き合わせだけを残す。
RSpec.describe CarrierTracking do
  it "covers every carrier defined on Order" do
    expect(CarrierTracking::URL_TEMPLATES.keys).to match_array(Order::CARRIERS.keys)
  end
end
