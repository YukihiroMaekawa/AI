# frozen_string_literal: true

require "rails_helper"

RSpec.describe Shelf do
  it "qr_payload contains warehouse, location and shelf codes" do
    expect(shelves(:a001_001).qr_payload).to eq("SHELF1:MAIN:A001:001")
    expect(shelves(:a002_001).qr_payload).to eq("SHELF1:MAIN:A002:001")
  end

  it "code must be unique within a location but can repeat across locations" do
    duplicate = Shelf.new(location: locations(:a001), code: "001")
    expect(duplicate.valid?).to be_falsey
    expect(duplicate.errors[:code]).to be_present

    other_location = Location.create!(warehouse: warehouses(:sub), code: "B001", name: "サブロケ")
    shelf = Shelf.new(location: other_location, code: "001", name: "棚")
    expect(shelf.valid?).to be_truthy
  end

  it "cannot be destroyed while a shipment box item references it as the source shelf" do
    data = create_stocked_product(code: "SKU-SHELF-RET", quantity: 3)
    create_packed_order(order_number: "ORD-SHELF-RET", product: data[:product], quantity: 1,
                        warehouse: data[:warehouse])
    # 在庫行側の参照だけを外し、箱明細の引当元スナップショットで止まることを見る
    data[:stock].update_columns(shelf_id: shelves(:a001_001).id)

    expect(data[:shelf].destroy).to be(false)
    expect(data[:shelf].errors[:base]).to include("出荷実績が存在する棚は削除できません")
  end
end
