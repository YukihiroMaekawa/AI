# frozen_string_literal: true

require "rails_helper"

# 棚卸し（倉庫単位）の開始・実数入力・確定・取消。
# 在庫を扱うため、差異の向き（増・減・なし）と引当済み数との関係は
# 全組み合わせ（C2）で固定する。
RSpec.describe "Inventory::Stocktaking" do
  def create_warehouse(code)
    Warehouse.create!(code: code, name: "棚卸し倉庫#{code}")
  end

  def start_stocktaking(warehouse)
    Inventory::Stocktaking::Start.call(warehouse: warehouse)
  end

  def record_all(stocktaking, counted_by_sku)
    counts = stocktaking.stocktaking_lines.to_h do |line|
      [ line.id, counted_by_sku.fetch(line.sku) ]
    end
    Inventory::Stocktaking::RecordCounts.call(stocktaking: stocktaking, counts: counts)
  end

  describe "開始（Start）" do
    it "対象倉庫の在庫だけを明細へスナップショットし、在庫には触らない" do
      warehouse = create_warehouse("STK-A")
      other = create_warehouse("STK-B")
      target = create_stocked_product(code: "STK-001", quantity: 10, allocated_quantity: 3,
                                      warehouse: warehouse)
      create_stocked_product(code: "STK-002", quantity: 0, warehouse: warehouse)
      create_stocked_product(code: "STK-003", quantity: 7, warehouse: other)

      stocktaking = nil
      expect { stocktaking = start_stocktaking(warehouse) }
        .not_to change { StockMovement.count }

      expect(stocktaking).to be_counting
      expect(stocktaking.warehouse).to eq(warehouse)
      lines = stocktaking.stocktaking_lines
      expect(lines.map(&:sku)).to contain_exactly("STK-001", "STK-002")
      line = lines.find { |l| l.sku == "STK-001" }
      expect(line.book_quantity).to eq(10)
      expect(line.allocated_quantity).to eq(3)
      expect(line.counted_quantity).to be_nil
      expect(line.difference).to be_nil
      expect(line.difference_label).to eq("未入力")
      expect(line.shelf_label).to eq(target[:shelf].full_label)
      expect(target[:stock].reload.quantity).to eq(10)
    end

    it "在庫のない倉庫でも開始でき、明細0件で確定できる" do
      stocktaking = start_stocktaking(create_warehouse("STK-EMPTY"))

      expect(stocktaking.stocktaking_lines).to be_empty
      expect(stocktaking).to be_completable
      Inventory::Stocktaking::Complete.call(stocktaking: stocktaking)
      expect(stocktaking.reload).to be_completed
      expect(stocktaking.completed_at).to be_present
    end
  end

  describe "実数入力（RecordCounts）" do
    it "実数を保存し、差異が分かる。在庫には触らない" do
      warehouse = create_warehouse("STK-C")
      data = create_stocked_product(code: "STK-010", quantity: 10, warehouse: warehouse)
      stocktaking = start_stocktaking(warehouse)

      record_all(stocktaking, "STK-010" => 8)

      line = stocktaking.stocktaking_lines.first.reload
      expect(line.counted_quantity).to eq(8)
      expect(line.difference).to eq(-2)
      expect(line.difference_label).to eq("-2")
      expect(data[:stock].reload.quantity).to eq(10)
      expect(StockMovement.where(sku: "STK-010")).to be_empty
    end

    it "空欄で未入力に戻せる" do
      warehouse = create_warehouse("STK-D")
      create_stocked_product(code: "STK-011", quantity: 10, warehouse: warehouse)
      stocktaking = start_stocktaking(warehouse)
      record_all(stocktaking, "STK-011" => 10)

      record_all(stocktaking, "STK-011" => "")

      expect(stocktaking.stocktaking_lines.first.reload.counted_quantity).to be_nil
      expect(stocktaking.reload).not_to be_completable
    end

    it "負数・非整数・対象外の明細は全体を止める" do
      warehouse = create_warehouse("STK-E")
      create_stocked_product(code: "STK-012", quantity: 10, warehouse: warehouse)
      stocktaking = start_stocktaking(warehouse)
      line = stocktaking.stocktaking_lines.first

      [ -1, "abc", "1.5" ].each do |invalid|
        expect do
          Inventory::Stocktaking::RecordCounts.call(
            stocktaking: stocktaking, counts: { line.id => invalid }
          )
        end.to raise_error(Inventory::Stocktaking::InvalidOperation)
      end
      expect do
        Inventory::Stocktaking::RecordCounts.call(
          stocktaking: stocktaking, counts: { 999_999 => 1 }
        )
      end.to raise_error(Inventory::Stocktaking::InvalidOperation, /対象外/)
      expect(line.reload.counted_quantity).to be_nil
    end
  end

  describe "確定（Complete）" do
    it "増・減・差異なしを反映し、差異のある明細だけ台帳に記録する" do
      warehouse = create_warehouse("STK-F")
      plus = create_stocked_product(code: "STK-020", quantity: 10, warehouse: warehouse)
      minus = create_stocked_product(code: "STK-021", quantity: 10, warehouse: warehouse)
      same = create_stocked_product(code: "STK-022", quantity: 10, warehouse: warehouse)
      stocktaking = start_stocktaking(warehouse)
      record_all(stocktaking, "STK-020" => 13, "STK-021" => 6, "STK-022" => 10)

      Inventory::Stocktaking::Complete.call(stocktaking: stocktaking)

      expect(plus[:stock].reload.quantity).to eq(13)
      expect(minus[:stock].reload.quantity).to eq(6)
      expect(same[:stock].reload.quantity).to eq(10)
      expect(stocktaking.reload).to be_completed

      movements = StockMovement.where(kind: "stocktaking").order(:sku)
      expect(movements.map { |m| [ m.sku, m.quantity_delta, m.quantity_after ] })
        .to eq([ [ "STK-020", 3, 13 ], [ "STK-021", -4, 6 ] ])
      expect(movements.map(&:reference_label).uniq).to eq([ "棚卸し ##{stocktaking.id}" ])
      expect(movements.first.kind_label).to eq("棚卸し")
    end

    it "棚卸し中の入出庫を消さず、差異だけを現在の在庫数へ反映する" do
      warehouse = create_warehouse("STK-G")
      data = create_stocked_product(code: "STK-030", quantity: 10, warehouse: warehouse)
      stocktaking = start_stocktaking(warehouse)
      record_all(stocktaking, "STK-030" => 8)
      data[:stock].update!(quantity: 7) # 棚卸し中に3個出庫された想定

      Inventory::Stocktaking::Complete.call(stocktaking: stocktaking)

      expect(data[:stock].reload.quantity).to eq(5)
      movement = StockMovement.where(sku: "STK-030", kind: "stocktaking").last
      expect(movement.quantity_delta).to eq(-2)
      expect(movement.quantity_after).to eq(5)
    end

    it "未入力の明細があると確定できず、在庫も状態も変わらない" do
      warehouse = create_warehouse("STK-H")
      data = create_stocked_product(code: "STK-040", quantity: 10, warehouse: warehouse)
      stocktaking = start_stocktaking(warehouse)

      expect { Inventory::Stocktaking::Complete.call(stocktaking: stocktaking) }
        .to raise_error(Inventory::Stocktaking::InvalidOperation, /未入力/)
      expect(data[:stock].reload.quantity).to eq(10)
      expect(stocktaking.reload).to be_counting
    end

    it "確定済み・取消済みは再確定できず、二重反映しない" do
      warehouse = create_warehouse("STK-I")
      data = create_stocked_product(code: "STK-050", quantity: 10, warehouse: warehouse)
      stocktaking = start_stocktaking(warehouse)
      record_all(stocktaking, "STK-050" => 12)
      Inventory::Stocktaking::Complete.call(stocktaking: stocktaking)

      expect { Inventory::Stocktaking::Complete.call(stocktaking: stocktaking) }
        .to raise_error(Inventory::Stocktaking::InvalidOperation)
      expect(data[:stock].reload.quantity).to eq(12)
      expect(StockMovement.where(sku: "STK-050", kind: "stocktaking").count).to eq(1)
    end

    it "反映後の在庫数が0未満になる場合は全体を巻き戻す" do
      warehouse = create_warehouse("STK-J")
      first = create_stocked_product(code: "STK-060", quantity: 10, warehouse: warehouse)
      second = create_stocked_product(code: "STK-061", quantity: 10, warehouse: warehouse)
      stocktaking = start_stocktaking(warehouse)
      record_all(stocktaking, "STK-060" => 15, "STK-061" => 0)
      second[:stock].update!(quantity: 5) # 差異-10を反映すると-5になる

      expect { Inventory::Stocktaking::Complete.call(stocktaking: stocktaking) }
        .to raise_error(Inventory::Stocktaking::InvalidOperation, /0未満/)
      expect(first[:stock].reload.quantity).to eq(10)
      expect(second[:stock].reload.quantity).to eq(5)
      expect(stocktaking.reload).to be_counting
      expect(StockMovement.where(kind: "stocktaking")).to be_empty
    end

    it "在庫行が削除された明細は、差異がある場合だけ確定を止める" do
      warehouse = create_warehouse("STK-K")
      data = create_stocked_product(code: "STK-070", quantity: 10, warehouse: warehouse)
      stocktaking = start_stocktaking(warehouse)
      record_all(stocktaking, "STK-070" => 10)
      data[:stock].destroy!

      Inventory::Stocktaking::Complete.call(stocktaking: stocktaking)
      expect(stocktaking.reload).to be_completed
    end

    it "差異のある明細の在庫行が削除されていると確定できない" do
      warehouse = create_warehouse("STK-L")
      data = create_stocked_product(code: "STK-071", quantity: 10, warehouse: warehouse)
      stocktaking = start_stocktaking(warehouse)
      record_all(stocktaking, "STK-071" => 8)
      data[:stock].destroy!

      expect { Inventory::Stocktaking::Complete.call(stocktaking: stocktaking) }
        .to raise_error(Inventory::Stocktaking::InvalidOperation, /削除/)
      expect(stocktaking.reload).to be_counting
    end

    it "在庫が対象倉庫から移動していると確定できない" do
      warehouse = create_warehouse("STK-M")
      other = create_warehouse("STK-N")
      data = create_stocked_product(code: "STK-080", quantity: 10, warehouse: warehouse)
      moved = create_stocked_product(code: "STK-081", quantity: 1, warehouse: other)
      stocktaking = start_stocktaking(warehouse)
      record_all(stocktaking, "STK-080" => 8)
      data[:stock].update!(shelf: moved[:shelf])

      expect { Inventory::Stocktaking::Complete.call(stocktaking: stocktaking) }
        .to raise_error(Inventory::Stocktaking::InvalidOperation, /移動/)
      expect(data[:stock].reload.quantity).to eq(10)
    end

    # C2: 帳簿10に対する引当済み数×実数の全組み合わせ。
    # 反映後の在庫数（=実数）が引当済み数以上なら確定でき、
    # 下回る場合だけ確定できない（在庫編集と同じルール）
    [ 0, 5, 10 ].each do |allocated|
      [ 0, 5, 9, 10, 11 ].each do |counted|
        it "引当済み#{allocated}・実数#{counted}（帳簿10）は" \
           "#{counted >= allocated ? '確定できる' : '確定できない'}" do
          warehouse = create_warehouse("STK-C2-#{allocated}-#{counted}")
          data = create_stocked_product(code: "STK-C2-#{allocated}-#{counted}",
                                        quantity: 10, allocated_quantity: allocated,
                                        warehouse: warehouse)
          stocktaking = start_stocktaking(warehouse)
          record_all(stocktaking, data[:product_variant].sku => counted)

          if counted >= allocated
            Inventory::Stocktaking::Complete.call(stocktaking: stocktaking)
            expect(data[:stock].reload.quantity).to eq(counted)
            expect(stocktaking.reload).to be_completed
          else
            expect { Inventory::Stocktaking::Complete.call(stocktaking: stocktaking) }
              .to raise_error(Inventory::Stocktaking::InvalidOperation, /引当済み数/)
            expect(data[:stock].reload.quantity).to eq(10)
            expect(stocktaking.reload).to be_counting
            expect(StockMovement.where(kind: "stocktaking")).to be_empty
          end
        end
      end
    end
  end

  describe "取消（Cancel）" do
    it "棚卸し中は取り消せて、在庫は変わらない" do
      warehouse = create_warehouse("STK-O")
      data = create_stocked_product(code: "STK-090", quantity: 10, warehouse: warehouse)
      stocktaking = start_stocktaking(warehouse)
      record_all(stocktaking, "STK-090" => 3)

      Inventory::Stocktaking::Cancel.call(stocktaking: stocktaking)

      expect(stocktaking.reload).to be_cancelled
      expect(stocktaking.cancelled_at).to be_present
      expect(data[:stock].reload.quantity).to eq(10)
      expect(StockMovement.where(kind: "stocktaking")).to be_empty
    end

    it "確定済み・取消済みは取り消せず、実数入力も確定もできない" do
      warehouse = create_warehouse("STK-P")
      create_stocked_product(code: "STK-091", quantity: 10, warehouse: warehouse)
      stocktaking = start_stocktaking(warehouse)
      Inventory::Stocktaking::Cancel.call(stocktaking: stocktaking)

      expect { Inventory::Stocktaking::Cancel.call(stocktaking: stocktaking) }
        .to raise_error(Inventory::Stocktaking::InvalidOperation)
      expect { record_all(stocktaking, "STK-091" => 10) }
        .to raise_error(Inventory::Stocktaking::InvalidOperation)
      expect { Inventory::Stocktaking::Complete.call(stocktaking: stocktaking) }
        .to raise_error(Inventory::Stocktaking::InvalidOperation)
    end
  end
end
