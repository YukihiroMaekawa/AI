# frozen_string_literal: true

require "rails_helper"

# 商品画像（Active Storage・1枚）の形式・サイズ検証と削除、監査ログ記録
RSpec.describe ProductVariant, "商品画像" do
  def png_upload(filename = "product.png")
    Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files/product.png"),
                                 "image/png", original_filename: filename)
  end

  it "PNG画像を登録でき、表示用パスが取れる" do
    product = product_variants(:one)
    product.update!(image: png_upload)

    expect(product.image).to be_attached
    expect(product.image_path).to include("/rails/active_storage/blobs/")
  end

  it "画像が無い商品特性の表示用パスは nil" do
    expect(product_variants(:one).image_path).to be_nil
  end

  it "画像でない形式は登録できない" do
    product = product_variants(:one)
    product.image = Rack::Test::UploadedFile.new(
      Rails.root.join("spec/fixtures/files/not-image.txt"), "text/plain"
    )

    expect(product).not_to be_valid
    expect(product.errors[:image].join).to include("PNG / JPEG / GIF / WebP")
  end

  it "5MBを超える画像は登録できない" do
    product = product_variants(:one)
    io = StringIO.new("x" * (ProductVariant::IMAGE_MAX_BYTE_SIZE + 1))
    product.image.attach(io: io, filename: "big.png", content_type: "image/png")

    expect(product).not_to be_valid
    expect(product.errors[:image].join).to include("5MB 以下")
  end

  it "画像を差し替えると1枚だけになる" do
    product = product_variants(:one)
    product.update!(image: png_upload("before.png"))
    product.update!(image: png_upload("after.png"))

    expect(product.reload.image.filename.to_s).to eq("after.png")
    expect(ActiveStorage::Attachment.where(record: product, name: "image").count).to eq(1)
  end

  it "remove_image で画像を削除できる" do
    product = product_variants(:one)
    product.update!(image: png_upload)
    product.update!(remove_image: true)

    expect(product.reload.image).not_to be_attached
  end

  it "新しい画像と remove_image が同時なら差し替えを優先する" do
    product = product_variants(:one)
    product.update!(image: png_upload("before.png"))
    product.update!(image: png_upload("after.png"), remove_image: true)

    expect(product.reload.image.filename.to_s).to eq("after.png")
  end

  it "画像の差し替えが監査ログにファイル名の変更として残る" do
    product = product_variants(:one)
    product.update!(image: png_upload("before.png"))

    AuditContext.set(channel: "screen", feature: "products", action: "update") do
      product.update!(image: png_upload("after.png"))
    end

    log = AuditLog.where(subject_type: "ProductVariant", subject_id: product.id).order(:id).last
    expect(log.field_changes["image_filename"]).to eq(%w[before.png after.png])
  end
end
