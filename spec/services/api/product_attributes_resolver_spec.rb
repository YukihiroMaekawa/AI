# frozen_string_literal: true

require "rails_helper"

# 商品APIの属性解決（Api::V1::ProductAttributesResolver）の単体テスト。
# 特性の集合置き換え（一致・_destroy）の差分計算をここで直接担保する。
RSpec.describe Api::V1::ProductAttributesResolver do
  def permitted(params)
    ActionController::Parameters.new(params).permit(
      :code, :name, :product_plan_code,
      variants: Api::V1::ProductAttributesResolver::PERMITTED_VARIANT_FIELDS
    )
  end

  def variant_payload(overrides = {})
    { sales_code: "0001-1", sku: "1111", category: "衣料",
      weight_grams: 300, packing_type: "small" }.merge(overrides)
  end

  it "resolves variants into nested attributes split by variant and registry" do
    attributes, errors = described_class.call(permitted(
      code: "0001", name: "洋服", variants: [ variant_payload(color: "白", price: 1000) ]
    ))

    expect(errors).to eq([])
    variant = attributes[:product_variants_attributes].first
    expect(variant).to include(sales_code: "0001-1", sku: "1111", color: "白", price: 1000)
    expect(variant[:product_registry_attributes])
      .to include(category: "衣料", weight_grams: 300, packing_type: "small")
  end

  it "matches existing variants by sales_code or sku and destroys the rest" do
    product = products(:one)
    existing = product.product_variants.first
    other = create_product(code: "0002", sales_code: "0002-1", sku: "2222").product
    other_variant = other.product_variants.first
    product.product_variants << other_variant

    attributes, errors = described_class.call(
      permitted(variants: [ variant_payload(sales_code: "renamed", sku: existing.sku) ]),
      product: product
    )

    expect(errors).to eq([])
    variants = attributes[:product_variants_attributes]
    expect(variants.first[:id]).to eq(existing.id)
    expect(variants.first[:product_registry_attributes][:id]).to eq(existing.product_registry.id)
    expect(variants.last).to include("id" => other_variant.id, "_destroy" => true)
  end

  it "reports unknown plan and supplier codes with their param keys" do
    _attributes, errors = described_class.call(permitted(
      code: "0001", name: "洋服", product_plan_code: "NO-PLAN",
      variants: [ variant_payload(default_supplier_code: "NO-SUPPLIER") ]
    ))

    expect(errors).to eq([
      "product_plan_code: 商品企画コード「NO-PLAN」が存在しません",
      "variants[0].default_supplier_code: 仕入先コード「NO-SUPPLIER」が存在しません"
    ])
  end

  it "leaves variants untouched when the variants key is omitted" do
    attributes, errors = described_class.call(permitted(name: "変更後の商品A"),
                                              product: products(:one))

    expect(errors).to eq([])
    expect(attributes).not_to have_key(:product_variants_attributes)
  end
end
