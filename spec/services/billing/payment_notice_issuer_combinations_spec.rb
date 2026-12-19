# frozen_string_literal: true

require "rails_helper"

# 請求管理（仕入先への支払い通知）の発行。お金の処理のため C2:
# 締め日 × 請求期間の境界 × 発注ステータス × 税率 の組み合わせを固定する。
RSpec.describe Billing::PaymentNoticeIssuer do
  def create_supplier(code:, closing_day:)
    Supplier.create!(code: code, name: "仕入先#{code}", closing_day: closing_day)
  end

  def create_purchase_order(supplier:, order_date:, status: "completed",
                            lines: [ { quantity: 2, unit_price: 1000, tax_rate: 10 } ])
    variant = create_product(code: "PAY-#{SecureRandom.hex(3).upcase}")
    order = PurchaseOrder.new(supplier: supplier, warehouse: warehouses(:main),
                              order_date: order_date,
                              desired_delivery_date: order_date + 7,
                              status: status)
    lines.each do |line|
      order.purchase_order_lines.build(product_variant: variant, **line)
    end
    order.save!
    order
  end

  describe "締め期間の計算（Supplier#closing_period）" do
    # [締め日, 対象年月, 期間開始, 締め日]
    [
      [ 31, [ 2026, 12 ], Date.new(2026, 12, 1), Date.new(2026, 12, 31) ],
      [ 31, [ 2027, 2 ], Date.new(2027, 2, 1), Date.new(2027, 2, 28) ],
      [ 31, [ 2028, 2 ], Date.new(2028, 2, 1), Date.new(2028, 2, 29) ],
      [ 30, [ 2026, 12 ], Date.new(2026, 12, 1), Date.new(2026, 12, 30) ],
      [ 30, [ 2027, 2 ], Date.new(2027, 1, 31), Date.new(2027, 2, 28) ],
      [ 30, [ 2027, 3 ], Date.new(2027, 3, 1), Date.new(2027, 3, 30) ],
      [ 29, [ 2027, 2 ], Date.new(2027, 1, 30), Date.new(2027, 2, 28) ],
      [ 29, [ 2028, 2 ], Date.new(2028, 1, 30), Date.new(2028, 2, 29) ],
      [ 20, [ 2026, 12 ], Date.new(2026, 11, 21), Date.new(2026, 12, 20) ],
      [ 20, [ 2027, 1 ], Date.new(2026, 12, 21), Date.new(2027, 1, 20) ],
      [ 1, [ 2026, 12 ], Date.new(2026, 11, 2), Date.new(2026, 12, 1) ]
    ].each do |closing_day, (year, month), period_from, period_to|
      it "締め日#{closing_day}・#{year}年#{month}月は #{period_from}〜#{period_to}" do
        supplier = Supplier.new(closing_day: closing_day)
        expect(supplier.closing_period(year, month)).to eq([ period_from, period_to ])
      end
    end

    it "連続する月の期間は隙間なく・重なりなく続く" do
      [ 1, 15, 20, 28, 29, 30, 31 ].each do |closing_day|
        supplier = Supplier.new(closing_day: closing_day)
        periods = (1..12).map { |month| supplier.closing_period(2027, month) }
        periods.each_cons(2) do |(_from, to), (next_from, _next_to)|
          expect(next_from).to eq(to + 1)
        end
      end
    end
  end

  describe "発行" do
    it "締め期間内の完了した発注だけを集計し、明細と金額を保持する" do
      supplier = create_supplier(code: "PAY-A", closing_day: 20)
      # 期間内（2026/11/21〜2026/12/20）: 境界日を含む
      create_purchase_order(supplier: supplier, order_date: Date.new(2026, 11, 21),
                            lines: [ { quantity: 2, unit_price: 1000, tax_rate: 10 },
                                     { quantity: 1, unit_price: 500, tax_rate: 8 } ])
      create_purchase_order(supplier: supplier, order_date: Date.new(2026, 12, 20),
                            lines: [ { quantity: 3, unit_price: 333, tax_rate: 10 } ])
      # 期間外
      create_purchase_order(supplier: supplier, order_date: Date.new(2026, 11, 20))
      create_purchase_order(supplier: supplier, order_date: Date.new(2026, 12, 21))
      # 完了以外は対象外
      %w[draft ordered cancelled].each do |status|
        create_purchase_order(supplier: supplier, order_date: Date.new(2026, 12, 1),
                              status: status)
      end

      result = described_class.call(target_month: "2026-12", supplier: supplier,
                                    today: Date.new(2026, 12, 20))

      expect(result.issued.size).to eq(1)
      expect(result.skipped_count).to eq(0)
      notice = result.issued.first
      expect(notice.number).to match(/\APAY-202612-\d{6}\z/)
      expect(notice.period_from).to eq(Date.new(2026, 11, 21))
      expect(notice.period_to).to eq(Date.new(2026, 12, 20))
      expect(notice.closing_day).to eq(20)
      expect(notice.supplier_code).to eq("PAY-A")
      # 税抜 2000+500+999=3499、税額 発注1: 200+40、発注2: 99（999*10%切り捨て）
      expect(notice.amount_excluding_tax).to eq(3499)
      expect(notice.tax_amount).to eq(339)
      expect(notice.amount_including_tax).to eq(3838)
      expect(notice.tax_breakdown).to eq(
        [ { "tax_rate" => 10, "taxable_amount" => 2999, "tax_amount" => 299 },
          { "tax_rate" => 8, "taxable_amount" => 500, "tax_amount" => 40 } ]
      )
      expect(notice.supplier_payment_notice_lines.size).to eq(3)
    end

    it "発行後に発注が変わっても通知の金額は変わらない" do
      supplier = create_supplier(code: "PAY-B", closing_day: 31)
      order = create_purchase_order(supplier: supplier, order_date: Date.new(2026, 12, 10))
      notice = described_class.call(target_month: "2026-12", supplier: supplier,
                                    today: Date.new(2026, 12, 31)).issued.first

      order.purchase_order_lines.first.update!(quantity: 99)
      supplier.update!(name: "改名仕入先", closing_day: 15)

      notice.reload
      expect(notice.amount_including_tax).to eq(2200)
      expect(notice.supplier_name).to eq("仕入先PAY-B")
      expect(notice.closing_day).to eq(31)
      expect(notice.supplier_payment_notice_lines.first.quantity).to eq(2)
    end

    it "締め日がまだ来ていない仕入先を指定すると発行できない" do
      supplier = create_supplier(code: "PAY-C", closing_day: 20)
      create_purchase_order(supplier: supplier, order_date: Date.new(2026, 12, 1))

      expect {
        described_class.call(target_month: "2026-12", supplier: supplier,
                             today: Date.new(2026, 12, 19))
      }.to raise_error(Billing::InvalidOperation, /締め日がまだ来ていない/)
      expect(SupplierPaymentNotice.count).to eq(0)
    end

    it "全仕入先発行では締め日前・仕入れなし・発行済みを見送る" do
      closed = create_supplier(code: "PAY-D", closing_day: 10)
      create_purchase_order(supplier: closed, order_date: Date.new(2026, 12, 5))
      not_closed = create_supplier(code: "PAY-E", closing_day: 25)
      create_purchase_order(supplier: not_closed, order_date: Date.new(2026, 12, 5))
      no_purchase = create_supplier(code: "PAY-F", closing_day: 10)
      issued = create_supplier(code: "PAY-G", closing_day: 10)
      create_purchase_order(supplier: issued, order_date: Date.new(2026, 12, 5))
      described_class.call(target_month: "2026-12", supplier: issued,
                           today: Date.new(2026, 12, 19))

      result = described_class.call(target_month: "2026-12",
                                    today: Date.new(2026, 12, 19))

      expect(result.issued.map(&:supplier_code)).to eq([ "PAY-D" ])
      # フィクスチャの仕入先2件（仕入れなし）も見送りに含まれる
      expect(result.skipped_count).to eq(5)
      expect(no_purchase.supplier_payment_notices).to be_empty
    end

    it "取消後は同じ締め日で再発行できる" do
      supplier = create_supplier(code: "PAY-H", closing_day: 31)
      create_purchase_order(supplier: supplier, order_date: Date.new(2026, 12, 10))
      notice = described_class.call(target_month: "2026-12", supplier: supplier,
                                    today: Date.new(2026, 12, 31)).issued.first
      Billing::PaymentNoticeCanceller.call(notice: notice)

      result = described_class.call(target_month: "2026-12", supplier: supplier,
                                    today: Date.new(2026, 12, 31))

      expect(result.issued.size).to eq(1)
      expect(result.issued.first.number).not_to eq(notice.number)
      expect(SupplierPaymentNotice.where(status: :issued).count).to eq(1)
    end

    it "取消済みの通知は再度取り消せない" do
      supplier = create_supplier(code: "PAY-I", closing_day: 31)
      create_purchase_order(supplier: supplier, order_date: Date.new(2026, 12, 10))
      notice = described_class.call(target_month: "2026-12", supplier: supplier,
                                    today: Date.new(2026, 12, 31)).issued.first
      Billing::PaymentNoticeCanceller.call(notice: notice)

      expect { Billing::PaymentNoticeCanceller.call(notice: notice) }
        .to raise_error(Billing::InvalidOperation, /発行済み/)
    end

    it "対象月が不正なら発行できない" do
      expect { described_class.call(target_month: "") }
        .to raise_error(Billing::InvalidOperation, /対象月/)
      expect { described_class.call(target_month: "2026-13") }
        .to raise_error(Billing::InvalidOperation, /対象月/)
    end
  end
end
