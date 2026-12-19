# frozen_string_literal: true

# 出荷完了時の売上計上（注文明細単位）。既に返品登録済みの箱があれば
# その分のマイナス計上も同じ売上日で行う。
# 新たに計上した明細がある場合だけ sale.recorded を発火する
# （再実行で計上済み明細しか無い場合は発火しない）。
# 売上行と Webhook 配送予定を同じトランザクションで作成する
class Sales::SalesRecorder
  class RecordSale
    def self.call(order, sale_date: Time.zone.today)
      new(order, sale_date: sale_date).call
    end

    def initialize(order, sale_date:)
      @order = order
      @sale_date = sale_date
    end

    def call
      @order.transaction do
        lines = @order.order_lines.includes(product_variant: :product).select(&:priced?)
        tax_by_line_id = allocate_tax(lines)
        recorded = lines.filter_map { |line| record_line(line, tax_by_line_id) }
        record_pending_returns!
        dispatch_sale_recorded(recorded)
        recorded
      end
    end

    private

    # 明細1件の売上行を作成する（計上済みなら nil）
    def record_line(line, tax_by_line_id)
      return if SalesRecord.exists?(kind: "sale", order_line_id: line.id)

      SalesRecord.create!(
        sale_date: @sale_date, kind: "sale",
        customer: @order.customer, order: @order, order_number: @order.order_number,
        order_line: line, product_variant: line.product_variant,
        product_code: line.product_variant.product_code,
        product_name: line.product_variant.product_name,
        sales_code: line.product_variant.sales_code, sku: line.product_variant.sku,
        color: line.product_variant.color, size: line.product_variant.size,
        quantity: line.quantity, unit_price: line.unit_price,
        tax_rate: line.tax_rate,
        amount_excluding_tax: line.amount,
        tax_amount: tax_by_line_id.fetch(line.id),
        amount_including_tax: line.amount + tax_by_line_id.fetch(line.id)
      )
    end

    # 売上計上の Webhook 通知（計上した明細が1件以上あるときだけ）
    def dispatch_sale_recorded(recorded)
      return if recorded.empty?

      Webhooks::Dispatcher.call(
        event: "sale.recorded",
        data: Api::V1::SaleSerializer.new(@order, recorded).as_json,
        subject_label: Webhooks::Payload.subject_label(@order)
      )
    end

    # 出荷完了前に返品登録されていた箱のマイナス計上。
    # まとめ出荷の共通箱では他注文の明細も含まれるが、他注文が未計上なら
    # その明細はスキップされ、他注文の計上時に拾われる
    def record_pending_returns!
      @order.containing_boxes.where(status: "returned").includes(:shipment_return).each do |box|
        next if box.shipment_return.nil?

        RecordReturn.call(box.shipment_return, sale_date: @sale_date)
      end
    end

    # 税率グループ税額（TaxCalculator）の明細按分。
    # 戻り値は order_line.id => 税額
    def allocate_tax(lines)
      lines.group_by(&:tax_rate).each_with_object({}) do |(rate, grouped), result|
        grouped.each { |line| result[line.id] = line.amount * rate / 100 }
        group_tax = TaxCalculator.breakdown(grouped).first[:tax_amount]
        remainder = group_tax - grouped.sum { |line| result[line.id] }
        # 端数は最大金額の明細（同額は先頭＝IDの小さい方）に寄せる
        target = grouped.max_by { |line| [ line.amount, -line.id ] }
        result[target.id] += remainder
      end
    end
  end
end
