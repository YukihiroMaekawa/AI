# frozen_string_literal: true

require "rails_helper"

RSpec.describe InboundSchedule do
  def build_schedule(overrides = {}, lines: [ { product_variant: product_variants(:one), quantity: 2 } ])
    schedule = InboundSchedule.new({
      schedule_number: "INB-2026-100",
      supplier: suppliers(:sup_one),
      warehouse: warehouses(:main),
      scheduled_date: Date.new(2026, 12, 20)
    }.merge(overrides))
    lines.each { |line| schedule.inbound_schedule_lines.build(line) }
    schedule
  end

  it "is valid with header and lines, and starts as pending" do
    schedule = build_schedule
    expect(schedule).to be_valid
    expect(schedule.status).to eq("pending")
    expect(schedule.status_label).to eq("予定")
    expect(schedule).to be_editable
  end

  it "requires schedule_number, supplier, warehouse and scheduled_date" do
    expect(build_schedule({ schedule_number: "" })).not_to be_valid
    expect(build_schedule({ supplier: nil })).not_to be_valid
    expect(build_schedule({ warehouse: nil })).not_to be_valid
    expect(build_schedule({ scheduled_date: nil })).not_to be_valid
  end

  it "schedule_number must be unique" do
    expect(build_schedule({ schedule_number: "INB-2026-001" })).not_to be_valid
  end

  it "requires at least one line" do
    schedule = build_schedule({}, lines: [])
    expect(schedule).not_to be_valid
    expect(schedule.errors[:inbound_schedule_lines]).to be_present
  end

  it "normalize_lines merges the same SKU and drops blank rows" do
    lines = InboundSchedule.normalize_lines([
      { product_variant_id: 1, quantity: 2 },
      { product_variant_id: 1, quantity: 3 },
      { product_variant_id: "", quantity: 9 },
      { product_variant_id: 2, quantity: 4 }
    ])
    expect(lines).to eq([ { product_variant_id: 1, quantity: 5 }, { product_variant_id: 2, quantity: 4 } ])
  end

  it "total_quantity sums line quantities" do
    expect(inbound_schedules(:inb_001).total_quantity).to eq(15)
  end

  it "status_options lists pending and received" do
    expect(InboundSchedule.status_options).to eq([
      { value: "pending", label: "予定" },
      { value: "received", label: "入庫済" }
    ])
  end

  it "update_with_lines replaces lines and header while pending" do
    schedule = inbound_schedules(:inb_001)
    schedule.update_with_lines(
      { supplier_id: suppliers(:sup_two).id, scheduled_date: Date.new(2026, 12, 22) },
      [ { product_variant_id: product_variants(:two).id, quantity: 8 } ]
    )
    schedule.reload
    expect(schedule.supplier).to eq(suppliers(:sup_two))
    expect(schedule.scheduled_date).to eq(Date.new(2026, 12, 22))
    expect(schedule.inbound_schedule_lines.map { |l| [ l.product_variant, l.quantity ] })
      .to eq([ [ product_variants(:two), 8 ] ])
  end

  it "received schedule cannot be edited or destroyed" do
    schedule = inbound_schedules(:inb_002)
    expect(schedule).not_to be_editable
    expect(schedule.status_label).to eq("入庫済")

    schedule.supplier = suppliers(:sup_one)
    expect(schedule).not_to be_valid
    expect(schedule.errors[:base]).to include("入庫済みの入庫予定は変更できません。先に入庫を取り消してください")

    expect(schedule.destroy).to be(false)
    expect(schedule.errors[:base]).to include("入庫済みの入庫予定は削除できません")
  end

  it "filtered narrows by number, supplier, warehouse, SKU, status and date range" do
    expect(InboundSchedule.filtered(schedule_number: "001"))
      .to eq([ inbound_schedules(:inb_001) ])
    expect(InboundSchedule.filtered(supplier_id: suppliers(:sup_two).id))
      .to eq([ inbound_schedules(:inb_002) ])
    expect(InboundSchedule.filtered(product_variant_id: product_variants(:two).id))
      .to eq([ inbound_schedules(:inb_001) ])
    expect(InboundSchedule.filtered(status: "received"))
      .to eq([ inbound_schedules(:inb_002) ])
    expect(InboundSchedule.filtered(scheduled_from: "2026-12-16", scheduled_to: "2026-12-31"))
      .to eq([ inbound_schedules(:inb_002) ])

    in_sub = build_schedule({ schedule_number: "INB-2026-200", warehouse: warehouses(:sub) })
    in_sub.save!
    expect(InboundSchedule.filtered(warehouse_id: warehouses(:sub).id)).to eq([ in_sub ])
    expect(InboundSchedule.filtered(warehouse_id: warehouses(:main).id))
      .to match_array([ inbound_schedules(:inb_001), inbound_schedules(:inb_002) ])
  end

  it "overdue? and days_overdue judge by scheduled date and status" do
    today = Date.new(2026, 12, 20)
    pending = inbound_schedules(:inb_001) # 入庫予定日 2026-12-15、予定
    expect(pending.overdue?(today)).to be_truthy
    expect(pending.days_overdue(today)).to eq(5)

    # 入庫予定日当日はまだ遅延ではない
    expect(pending.overdue?(Date.new(2026, 12, 15))).to be_falsey

    # 入庫済みは入庫予定日を過ぎても遅延に含めない
    expect(inbound_schedules(:inb_002).overdue?(today)).to be_falsey
  end

  it "InboundSchedule.overdue returns pending schedules past scheduled date, most overdue first" do
    today = Date.new(2026, 12, 20)
    older = build_schedule({ schedule_number: "INB-2026-300",
                             scheduled_date: Date.new(2026, 12, 10) })
    older.save!
    due_today = build_schedule({ schedule_number: "INB-2026-301", scheduled_date: today })
    due_today.save!

    expect(InboundSchedule.overdue(today)).to eq([ older, inbound_schedules(:inb_001) ])
  end

  it "masters referenced by a schedule cannot be destroyed" do
    warehouse = warehouses(:main)
    expect(warehouse.destroy).to be(false)
    expect(warehouse.errors[:base]).to include("入庫予定が存在する倉庫は削除できません")

    product = products(:two)
    expect(product.destroy).to be(false)
    expect(product.errors[:base]).to include("入庫予定が存在する商品は削除できません")

    shelf = shelves(:a001_001)
    expect(shelf.destroy).to be(false)
    expect(shelf.errors[:base]).to include("入庫実績が存在する棚は削除できません")
  end
end
