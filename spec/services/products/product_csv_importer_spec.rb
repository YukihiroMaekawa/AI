# frozen_string_literal: true

require "rails_helper"

# 委譲検証: 行解析は Products::ProductCsvRowParser のspecで担保し、
# インポーターは事前読み込み・保存・件数集計だけを検証する（ロンドン派）
RSpec.describe Products::ProductCsvImporter do
  it "行解析を行パーサーへ委譲して保存する" do
    parser = instance_double(Products::ProductCsvRowParser)
    allow(parser).to receive(:product_header).and_return([ { code: "0001", name: "洋服" }, nil ])
    allow(parser).to receive(:plan_attributes).and_return([ nil, nil ])
    allow(parser).to receive(:variant_row).and_return(
      [ { existing: nil,
          variant: { sales_code: "0001-1", sku: "1111", color: "白", size: "100",
                     price: 1500, tax_rate: 10 },
          registry: { category: "衣類", weight_grams: 300, packing_type: "small",
                      mail_delivery: false, cool_delivery: false, hazardous: false,
                      fragile: false, volume_rate: 20, low_stock_threshold: 5,
                      default_supplier: nil, coupon: false } }, nil ]
    )
    allow(Products::ProductCsvRowParser).to receive(:new).and_return(parser)

    content = ([ described_class::HEADERS.join(",") ] +
               [ "0001,洋服,,,,,0001-1,1111,白,100,1500,10,衣類,300,small," \
                 "false,false,false,false,20,5,,false" ]).join("\n") + "\n"
    result = nil
    expect { result = described_class.call(content) }.to change { Product.count }.by(1)

    expect(parser).to have_received(:product_header)
    expect(parser).to have_received(:plan_attributes)
    expect(parser).to have_received(:variant_row).with(anything, "0001")
    expect(result.imported).to eq(1)
    expect(result.skipped).to eq(0)
  end

  it "商品ヘッダーが不正なグループの行数とエラーを記録する" do
    rows = described_class::TEMPLATE_ROWS.map do |template_row|
      template_row.dup.tap do |row|
        row[0] = "SKIP-NAME"
        row[1] = ""
      end
    end
    content = CSV.generate do |csv|
      csv << described_class::HEADERS
      rows.each { |row| csv << row }
    end

    result = described_class.call(content)

    expect(result.skipped).to eq(2)
    expect(result.errors).to eq(
      [ { line: 2, reason: "商品名が未入力です" } ]
    )
  end
end
