# frozen_string_literal: true

require "rails_helper"

RSpec.describe PackingInsertSetting do
  it "requires a valid period, exactly one target, and at least one flagged insert item" do
    insert = create_product(code: "INSERT-VALID", insert_item: true)
    invalid = described_class.new(
      target_type: "product",
      starts_on: Date.new(2026, 12, 31),
      ends_on: Date.new(2026, 12, 1),
      items_attributes: [ { product_registry_id: insert.product_registry.id, quantity: 1 } ]
    )

    expect(invalid).not_to be_valid
    expect(invalid.errors[:base]).to be_present
    expect(invalid.errors[:ends_on]).to be_present

    no_items = described_class.new(target_type: "all_orders")
    expect(no_items).not_to be_valid
    expect(no_items.errors[:items]).to be_present

    unflagged = create_product(code: "INSERT-NOT-FLAGGED")
    invalid_item = described_class.new(
      target_type: "all_orders",
      items_attributes: [ { product_registry_id: unflagged.product_registry.id, quantity: 1 } ]
    )
    expect(invalid_item).not_to be_valid
    expect(invalid_item.items.first.errors[:product_registry]).to be_present
  end
end
