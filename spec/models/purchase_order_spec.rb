# frozen_string_literal: true

require "rails_helper"

# 発注の金額・税額計算とステータス遷移のスペック。
# お金を扱うため、税率（10%／8%）×端数×ステータスの組み合わせを網羅する（C2）。
RSpec.describe PurchaseOrder do
  def build_purchase_order(lines:, status: "draft", order_date: Date.new(2026, 12, 11))
    purchase_order = PurchaseOrder.new(
      supplier: suppliers(:sup_one), warehouse: warehouses(:main),
      order_date: order_date, desired_delivery_date: order_date + 7, status: status
    )
    purchase_order.build_lines(lines)
    purchase_order
  end

  def line(product: products(:one), quantity: 1, unit_price: 100, tax_rate: 10)
    { product_variant_id: product.id, quantity: quantity, unit_price: unit_price, tax_rate: tax_rate }
  end

  describe "発注番号の自動採番" do
    it "PO-<発注日>-<連番6桁> の形式で振られ、重複しない" do
      first = build_purchase_order(lines: [ line ])
      first.save!
      second = build_purchase_order(lines: [ line ])
      second.save!

      expect(first.order_number).to match(/\APO-20261211-\d{6}\z/)
      expect(second.order_number).to match(/\APO-20261211-\d{6}\z/)
      expect(second.order_number).not_to eq(first.order_number)
    end
  end

  describe "金額・税額計算" do
    it "単一税率10%: 小計・税額・合計" do
      purchase_order = build_purchase_order(lines: [ line(quantity: 3, unit_price: 1000) ])

      expect(purchase_order.subtotal).to eq(3000)
      expect(purchase_order.tax_breakdown).to eq(
        [ { tax_rate: 10, taxable_amount: 3000, tax_amount: 300 } ]
      )
      expect(purchase_order.tax_total).to eq(300)
      expect(purchase_order.total_amount).to eq(3300)
    end

    it "税率混在（10%と8%）: 税率ごとに内訳を出し、高い税率から並ぶ" do
      purchase_order = build_purchase_order(lines: [
        line(quantity: 1, unit_price: 1000, tax_rate: 8),
        line(product: products(:two), quantity: 2, unit_price: 500, tax_rate: 10)
      ])

      expect(purchase_order.subtotal).to eq(2000)
      expect(purchase_order.tax_breakdown).to eq([
        { tax_rate: 10, taxable_amount: 1000, tax_amount: 100 },
        { tax_rate: 8, taxable_amount: 1000, tax_amount: 80 }
      ])
      expect(purchase_order.tax_total).to eq(180)
      expect(purchase_order.total_amount).to eq(2180)
    end

    it "端数は税率ごとに1回だけ切り捨てる（明細ごとの切り捨てはしない）" do
      # 明細ごとに切り捨てると 15円×10%→1円 が2件で2円だが、
      # 税率ごとに合計してから切り捨てると 30円×10%→3円になる
      purchase_order = build_purchase_order(lines: [
        line(quantity: 1, unit_price: 15, tax_rate: 10),
        line(product: products(:two), quantity: 1, unit_price: 15, tax_rate: 10)
      ])

      expect(purchase_order.tax_breakdown).to eq(
        [ { tax_rate: 10, taxable_amount: 30, tax_amount: 3 } ]
      )
      expect(purchase_order.total_amount).to eq(33)
    end

    it "8%の端数切り捨て: 99円×8%=7.92円→7円" do
      purchase_order = build_purchase_order(lines: [ line(quantity: 1, unit_price: 99, tax_rate: 8) ])

      expect(purchase_order.tax_total).to eq(7)
      expect(purchase_order.total_amount).to eq(106)
    end

    it "単価0円の明細があっても計算できる" do
      purchase_order = build_purchase_order(lines: [
        line(quantity: 5, unit_price: 0, tax_rate: 10),
        line(product: products(:two), quantity: 1, unit_price: 200, tax_rate: 8)
      ])

      expect(purchase_order.subtotal).to eq(200)
      expect(purchase_order.tax_total).to eq(16)
      expect(purchase_order.total_amount).to eq(216)
    end

    it "明細金額は数量×単価" do
      purchase_order = build_purchase_order(lines: [ line(quantity: 4, unit_price: 250) ])
      expect(purchase_order.purchase_order_lines.first.amount).to eq(1000)
      expect(purchase_order.total_quantity).to eq(4)
    end
  end

  describe "明細パラメータの正規化" do
    it "空行を除外し、同じ商品・単価・税率は合算する" do
      lines = PurchaseOrder.normalize_lines([
        { product_variant_id: "", quantity: 1, unit_price: 100, tax_rate: 10 },
        { product_variant_id: product_variants(:one).id, quantity: 2, unit_price: 100, tax_rate: 10 },
        { product_variant_id: product_variants(:one).id, quantity: 3, unit_price: 100, tax_rate: 10 }
      ])

      expect(lines).to eq(
        [ { product_variant_id: product_variants(:one).id, quantity: 5, unit_price: 100, tax_rate: 10 } ]
      )
    end

    it "同じ商品でも単価や税率が違えば分けたままにする" do
      lines = PurchaseOrder.normalize_lines([
        { product_variant_id: product_variants(:one).id, quantity: 1, unit_price: 100, tax_rate: 10 },
        { product_variant_id: product_variants(:one).id, quantity: 1, unit_price: 200, tax_rate: 10 },
        { product_variant_id: product_variants(:one).id, quantity: 1, unit_price: 100, tax_rate: 8 }
      ])

      expect(lines.size).to eq(3)
    end
  end

  describe "バリデーション" do
    it "明細が無いと保存できない" do
      purchase_order = build_purchase_order(lines: [])
      expect(purchase_order).not_to be_valid
    end

    it "税率は10%と8%だけ許可する" do
      expect(build_purchase_order(lines: [ line(tax_rate: 10) ])).to be_valid
      expect(build_purchase_order(lines: [ line(tax_rate: 8) ])).to be_valid
      expect(build_purchase_order(lines: [ line(tax_rate: 5) ])).not_to be_valid
      expect(build_purchase_order(lines: [ line(tax_rate: 0) ])).not_to be_valid
    end

    it "数量は1以上、単価は0以上の整数" do
      expect(build_purchase_order(lines: [ line(quantity: 0) ])).not_to be_valid
      expect(build_purchase_order(lines: [ line(unit_price: -1) ])).not_to be_valid
      expect(build_purchase_order(lines: [ line(unit_price: 0) ])).to be_valid
    end

    it "発注日と納品希望日が必須" do
      purchase_order = build_purchase_order(lines: [ line ])
      purchase_order.order_date = nil
      expect(purchase_order).not_to be_valid

      purchase_order = build_purchase_order(lines: [ line ])
      purchase_order.desired_delivery_date = nil
      expect(purchase_order).not_to be_valid
    end
  end

  describe "ステータス遷移" do
    # 全ステータス×全遷移の組み合わせ（許可される遷移だけが通る）
    {
      "draft" => { place_order: true, complete: false, cancel: true },
      "ordered" => { place_order: false, complete: true, cancel: true },
      "completed" => { place_order: false, complete: false, cancel: false },
      "cancelled" => { place_order: false, complete: false, cancel: false }
    }.each do |status, transitions|
      transitions.each do |action, allowed|
        it "#{status} から #{action} は#{allowed ? 'できる' : 'できない'}" do
          purchase_order = build_purchase_order(lines: [ line ], status: status)
          purchase_order.save!

          if allowed
            expect { purchase_order.public_send(:"#{action}!") }.not_to raise_error
          else
            expect { purchase_order.public_send(:"#{action}!") }
              .to raise_error(ActiveRecord::RecordInvalid)
            expect(purchase_order.reload.status).to eq(status)
          end
        end
      end
    end

    it "下書き→発注済→完了と進む" do
      purchase_order = build_purchase_order(lines: [ line ])
      purchase_order.save!
      purchase_order.place_order!
      expect(purchase_order).to be_ordered
      purchase_order.complete!
      expect(purchase_order).to be_completed
    end

    it "操作可否の判定がステータスと一致する" do
      draft = build_purchase_order(lines: [ line ], status: "draft")
      expect([ draft.editable?, draft.deletable?, draft.placeable?,
               draft.completable?, draft.cancellable? ])
        .to eq([ true, true, true, false, true ])

      ordered = build_purchase_order(lines: [ line ], status: "ordered")
      expect([ ordered.editable?, ordered.deletable?, ordered.placeable?,
               ordered.completable?, ordered.cancellable? ])
        .to eq([ false, false, false, true, true ])

      %w[completed cancelled].each do |status|
        purchase_order = build_purchase_order(lines: [ line ], status: status)
        expect([ purchase_order.editable?, purchase_order.deletable?, purchase_order.placeable?,
                 purchase_order.completable?, purchase_order.cancellable? ])
          .to eq([ false, false, false, false, false ])
      end
    end
  end

  describe "編集・削除のガード" do
    it "下書きは明細ごと更新でき、下書き以外は変更できない" do
      purchase_order = build_purchase_order(lines: [ line ])
      purchase_order.save!
      purchase_order.update_with_lines(
        { desired_delivery_date: Date.new(2026, 12, 25) },
        [ line(quantity: 9) ]
      )
      expect(purchase_order.reload.total_quantity).to eq(9)

      purchase_order.place_order!
      expect {
        purchase_order.update_with_lines({}, [ line(quantity: 1) ])
      }.to raise_error(ActiveRecord::RecordInvalid)
      expect(purchase_order.reload.total_quantity).to eq(9)
    end

    it "削除は下書きのみ" do
      draft = build_purchase_order(lines: [ line ])
      draft.save!
      expect { draft.destroy }.to change { PurchaseOrder.count }.by(-1)

      ordered = build_purchase_order(lines: [ line ], status: "ordered")
      ordered.save!
      expect(ordered.destroy).to be(false)
      expect(ordered.errors[:base]).to include("下書き以外の発注は削除できません")
    end
  end

  describe "削除ガード（参照側）" do
    it "発注が存在する仕入先は削除できない" do
      build_purchase_order(lines: [ line ]).save!
      supplier = suppliers(:sup_one)
      expect(supplier.destroy).to be(false)
      expect(supplier.errors[:base]).to include("発注が存在する仕入先は削除できません")
    end

    it "既定仕入先として設定されている仕入先は削除できない" do
      supplier = Supplier.create!(code: "SUP-900", name: "既定仕入先")
      product_registries(:one).update!(default_supplier: supplier)

      expect(supplier.destroy).to be(false)
      expect(supplier.errors[:base])
        .to include("既定仕入先として設定されている仕入先は削除できません")
    end

    it "発注明細が存在する商品特性は削除できない" do
      product = create_product(code: "SKU-900", name: "発注商品", category: "テスト",
                                weight_grams: 100, packing_type: "small")
      build_purchase_order(lines: [ line(product: product) ]).save!

      expect(product.destroy).to be(false)
      expect(product.errors[:base]).to include("発注が存在する商品特性は削除できません")
    end
  end

  describe "一覧の絞り込み" do
    before do
      build_purchase_order(lines: [ line ]).save!
      other = PurchaseOrder.new(
        supplier: suppliers(:sup_two), warehouse: warehouses(:sub),
        order_date: Date.new(2026, 12, 1), desired_delivery_date: Date.new(2026, 12, 8),
        status: "ordered"
      )
      other.build_lines([ line ])
      other.save!
      @other = other
    end

    it "仕入先・倉庫・ステータス・発注日範囲で絞り込める" do
      expect(PurchaseOrder.filtered(supplier_id: suppliers(:sup_two).id)).to eq([ @other ])
      expect(PurchaseOrder.filtered(warehouse_id: warehouses(:sub).id)).to eq([ @other ])
      expect(PurchaseOrder.filtered(status: "ordered")).to eq([ @other ])
      expect(PurchaseOrder.filtered(ordered_from: "2026-12-05")).not_to include(@other)
      expect(PurchaseOrder.filtered(ordered_to: "2026-12-05")).to eq([ @other ])
      expect(PurchaseOrder.filtered(order_number: @other.order_number)).to eq([ @other ])
    end
  end
end
