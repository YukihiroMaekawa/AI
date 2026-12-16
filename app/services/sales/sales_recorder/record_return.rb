# frozen_string_literal: true

# 返品登録時のマイナス計上（箱明細を注文明細ごとに集計）。
# 売上未計上の明細（出荷完了前の返品）はここでは計上せず、
# 売上計上時に RecordSale が拾う
class Sales::SalesRecorder
  class RecordReturn
    def self.call(shipment_return, sale_date: Time.zone.today)
      new(shipment_return, sale_date: sale_date).call
    end

    def initialize(shipment_return, sale_date:)
      @shipment_return = shipment_return
      @sale_date = sale_date
    end

    def call
      returned_quantities(@shipment_return.shipment_box).each do |line, quantity|
        record_line(line, quantity)
      end
    end

    private

    # 明細1件分の返品マイナス行を作成する（未計上・計上済みなら何もしない）
    def record_line(line, quantity)
      sale = SalesRecord.find_by(kind: "sale", order_line_id: line.id)
      return if sale.nil?
      return if SalesRecord.exists?(kind: "return",
                                     shipment_return_id: @shipment_return.id,
                                     order_line_id: line.id)

      amount_excluding_tax = quantity * sale.unit_price
      tax_amount = return_tax_amount(sale, quantity)
      SalesRecord.create!(
        sale_date: @sale_date, kind: "return",
        customer_id: sale.customer_id, order_id: sale.order_id,
        order_number: sale.order_number,
        order_line: line, product_variant_id: sale.product_variant_id,
        product_code: sale.product_code, product_name: sale.product_name,
        sales_code: sale.sales_code, sku: sale.sku, color: sale.color, size: sale.size,
        shipment_return: @shipment_return,
        quantity: -quantity, unit_price: sale.unit_price,
        tax_rate: sale.tax_rate,
        amount_excluding_tax: -amount_excluding_tax,
        tax_amount: -tax_amount,
        amount_including_tax: -(amount_excluding_tax + tax_amount)
      )
    end

    # 箱の中身を注文明細ごとの数量に集計する（1明細が複数の引当・箱明細に
    # 分かれていても合算する）
    def returned_quantities(box)
      box.items.includes(allocation: :order_line)
         .group_by { |item| item.allocation.order_line }
         .transform_values { |items| items.sum(&:quantity) }
    end

    # 返品分の税額（正数）。売上行の税額を数量比で按分し、
    # 累計返品数量が売上数量に達する最終返品では残額を全額取る
    def return_tax_amount(sale, return_quantity)
      already = SalesRecord.where(kind: "return", order_line_id: sale.order_line_id)
      already_quantity = -already.sum(:quantity)
      already_tax = -already.sum(:tax_amount)
      if already_quantity + return_quantity >= sale.quantity
        sale.tax_amount - already_tax
      else
        sale.tax_amount * return_quantity / sale.quantity
      end
    end
  end
end
