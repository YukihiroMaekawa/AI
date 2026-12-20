# frozen_string_literal: true

require "rails_helper"

# 商品特性・商品戸籍の項目リストの正（Products::ProductFields）が
# 商品CSV・商品API・画面フォームで共有されていることの固定。
# 列順が変わると往復CSVが静かに壊れるため、CSVの列順そのものも固定する
RSpec.describe Products::ProductFields do
  it "商品CSVの列順が共有項目リストと一致する" do
    expect(described_class::CSV_HEADERS).to eq(%w[
      product_code product_name product_plan_code product_plan_name
      artist_code sales_type ticket_issuance_method sales_start_on sales_end_on venue_code
      sales_code sku color size ticket_type price tax_rate
      category weight_grams packing_type packaging_size mail_delivery cool_delivery
      hazardous fragile volume_rate low_stock_threshold default_supplier_code
      coupon subscription_delivery artist_ticket
    ])
  end

  it "取り込み・出力の列定義が同じ正を参照する" do
    expect(Products::ProductCsvImporter::HEADERS).to eq(described_class::CSV_HEADERS)
    expect(Products::ProductCsvExporter::HEADERS).to eq(described_class::CSV_HEADERS)
  end

  it "商品APIの variants 項目が特性・戸籍・既定仕入先コードで構成される" do
    expect(Api::V1::ProductAttributesResolver::PERMITTED_VARIANT_FIELDS)
      .to match_array(described_class::VARIANT_FIELDS +
                      described_class::REGISTRY_FIELDS +
                      [ described_class::DEFAULT_SUPPLIER_CODE_FIELD ])
  end

  it "画面フォームの permit が特性・戸籍の項目を含む" do
    expect(ProductsController::REGISTRY_FIELDS)
      .to include(*described_class::REGISTRY_FIELDS)
    expect(ProductsController::VARIANT_FIELDS)
      .to include(*described_class::VARIANT_FIELDS)
  end

  it "戸籍の項目リストに既定仕入先コードを含めない" do
    expect(described_class::REGISTRY_FIELDS)
      .not_to include(described_class::DEFAULT_SUPPLIER_CODE_FIELD)
    expect(described_class::REGISTRY_FIELDS).to include(:artist_ticket)
  end

  describe "取り込み画面の列説明文" do
    it "各インポーターの HEADERS から生成される" do
      [ Products::ProductCsvImporter, Orders::OrderCsvImporter,
        Inbound::InboundCsvImporter ].each do |importer|
        expect(importer.columns_text)
          .to eq("CSVの列: #{importer::HEADERS.join(', ')}")
      end
    end
  end
end
