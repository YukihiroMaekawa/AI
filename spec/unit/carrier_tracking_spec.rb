# frozen_string_literal: true

require_relative "unit_helper"

# 配送業者の追跡リンク生成ルール（業者ごとの公式問い合わせURL）を固定する。
# Order::CARRIERS との突き合わせはモデルが必要なため、
# spec/services/shipping/carrier_tracking_spec.rb 側に残している。
RSpec.describe Shipping::CarrierTracking do
  let(:slip_number) { "DSP-20261201-000123-01" }

  it "builds the yamato inquiry url with the slip number prefilled" do
    expect(Shipping::CarrierTracking.url_for("yamato", slip_number)).to eq(
      "https://jizen.kuronekoyamato.co.jp/jizen/servlet/crjz.b.NQ0010?id=#{slip_number}"
    )
  end

  it "builds the sagawa inquiry url" do
    expect(Shipping::CarrierTracking.url_for("sagawa", slip_number)).to eq(
      "https://k2k.sagawa-exp.co.jp/p/web/okurijosearch.do?okurijoNo=#{slip_number}"
    )
  end

  it "builds the japan post direct search url" do
    expect(Shipping::CarrierTracking.url_for("japan_post", slip_number)).to eq(
      "https://trackings.post.japanpost.jp/services/srv/search/direct?reqCodeNo1=#{slip_number}"
    )
  end

  it "builds the seino inquiry url" do
    expect(Shipping::CarrierTracking.url_for("seino", slip_number)).to eq(
      "https://track.seino.co.jp/cgi-bin/gnpquery.pgm?GNPNO1=#{slip_number}"
    )
  end

  it "has a url template for each of the four carriers" do
    expect(Shipping::CarrierTracking::URL_TEMPLATES.keys).to match_array(%w[yamato sagawa japan_post seino])
  end

  it "returns nil for an unknown carrier" do
    expect(Shipping::CarrierTracking.url_for("unknown", slip_number)).to be_nil
    expect(Shipping::CarrierTracking.url_for(nil, slip_number)).to be_nil
  end

  it "returns nil when the tracking number is blank" do
    expect(Shipping::CarrierTracking.url_for("yamato", nil)).to be_nil
    expect(Shipping::CarrierTracking.url_for("yamato", "")).to be_nil
  end

  it "url-encodes the tracking number" do
    expect(Shipping::CarrierTracking.url_for("yamato", "A&B 1")).to eq(
      "https://jizen.kuronekoyamato.co.jp/jizen/servlet/crjz.b.NQ0010?id=A%26B%201"
    )
  end
end
