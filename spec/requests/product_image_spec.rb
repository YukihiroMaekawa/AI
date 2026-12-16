# frozen_string_literal: true

require "rails_helper"

# 商品マスター画面での商品特性（色・サイズ）ごとの画像アップロード・表示・削除
RSpec.describe "Product image" do
  def png_upload
    Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files/product.png"), "image/png")
  end

  it "登録時に画像をアップロードでき、一覧に画像URLが出る" do
    post products_path, params: { product: {
      code: "SKU-IMG", name: "画像付き商品",
      product_variants_attributes: [ {
        sales_code: "SKU-IMG", sku: "SKU-IMG", image: png_upload,
        product_registry_attributes: { category: "食品", weight_grams: 100,
                                       packing_type: "small" }
      } ]
    } }

    product = Product.find_by(code: "SKU-IMG")
    expect(product.product_variants.first.image).to be_attached

    get products_path
    expect(response.body).to include("/rails/active_storage/blobs/")
  end

  it "画面と同じ平坦な multipart 送信でも登録できる" do
    post products_path, params: {
      code: "SKU-FLAT", name: "平坦送信商品",
      product_variants_attributes: [ {
        sales_code: "SKU-FLAT", sku: "SKU-FLAT", image: png_upload,
        product_registry_attributes: { category: "食品", weight_grams: 100,
                                       packing_type: "small" }
      } ]
    }

    expect(Product.find_by(code: "SKU-FLAT")&.product_variants&.first&.image).to be_attached
  end

  it "画像でないファイルは登録できない" do
    post products_path, params: { product: {
      code: "SKU-TXT", name: "テキスト付き商品",
      product_variants_attributes: [ {
        sales_code: "SKU-TXT", sku: "SKU-TXT",
        image: Rack::Test::UploadedFile.new(
          Rails.root.join("spec/fixtures/files/not-image.txt"), "text/plain"
        ),
        product_registry_attributes: { category: "食品", weight_grams: 100,
                                       packing_type: "small" }
      } ]
    } }

    expect(Product.find_by(code: "SKU-TXT")).to be_nil
  end

  it "編集画面に現在の画像URLが出て、削除指定で消える" do
    product = products(:one)
    variant = product.product_variants.first
    variant.update!(image: png_upload)

    get edit_product_path(product)
    expect(response.body).to include("/rails/active_storage/blobs/")

    patch product_path(product), params: { product: {
      name: product.name,
      product_variants_attributes: [ { id: variant.id, remove_image: "1" } ]
    } }
    expect(variant.reload.image).not_to be_attached
  end
end
