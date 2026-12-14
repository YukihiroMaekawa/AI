# frozen_string_literal: true

require "rails_helper"

RSpec.describe OrphanBlobCleaner do
  def create_blob(created_at:)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("dummy"), filename: "dummy.png", content_type: "image/png"
    )
    blob.update!(created_at: created_at)
    blob
  end

  it "猶予期間を過ぎた未紐付けblobだけを削除し件数を返す" do
    old_orphan = create_blob(created_at: 2.days.ago)
    recent_orphan = create_blob(created_at: 1.hour.ago)
    attached = create_blob(created_at: 2.days.ago)
    product = Product.create!(code: "PRD-ORPHAN", name: "商品", category: "食品",
                              weight_grams: 100, packing_type: "small")
    product.image.attach(attached)
    product.save!

    expect(described_class.call).to eq(1)
    expect(ActiveStorage::Blob.exists?(old_orphan.id)).to be(false)
    expect(ActiveStorage::Blob.exists?(recent_orphan.id)).to be(true)
    expect(ActiveStorage::Blob.exists?(attached.id)).to be(true)
  end

  it "対象が無ければ0を返す" do
    expect(described_class.call).to eq(0)
  end
end
