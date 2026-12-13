# frozen_string_literal: true

require_relative "unit_helper"

# QRコードのSVG生成（伝票画面・棚QRラベルで共通）の出力形式を固定する。
RSpec.describe QrCodeSvg do
  it "returns a standalone svg document" do
    svg = QrCodeSvg.call("SHELF1:MAIN:A-01:1")

    expect(svg).to start_with('<?xml version="1.0" standalone="yes"?>')
    expect(svg).to include("<svg")
    expect(svg).to end_with("</svg>")
  end

  it "scales the svg size with module_size" do
    small = QrCodeSvg.call("SHELF1:MAIN:A-01:1", module_size: 3)
    large = QrCodeSvg.call("SHELF1:MAIN:A-01:1", module_size: 4)

    expect(small).to include('width="75"')
    expect(large).to include('width="100"')
  end

  it "produces different output for different payloads" do
    expect(QrCodeSvg.call("SHELF1:MAIN:A-01:1")).not_to eq(QrCodeSvg.call("SHELF1:MAIN:A-01:2"))
  end
end
