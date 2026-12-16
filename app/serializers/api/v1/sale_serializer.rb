# frozen_string_literal: true

module Api
  module V1
    # 売上計上（sale.recorded）のペイロード表現。
    # 出荷完了時に計上された注文明細単位の売上行と、その合計を持つ。
    # 金額は計上時点のスナップショット（SalesRecord）をそのまま載せる。
    class SaleSerializer
      def initialize(order, sales_records)
        @order = order
        @sales_records = sales_records
      end

      def as_json
        {
          order_number: @order.order_number,
          customer_code: @order.customer.code,
          sale_date: @sales_records.first&.sale_date&.iso8601,
          lines: @sales_records.map { |record| line(record) },
          amount_excluding_tax: @sales_records.sum(&:amount_excluding_tax),
          tax_amount: @sales_records.sum(&:tax_amount),
          amount_including_tax: @sales_records.sum(&:amount_including_tax)
        }
      end

      private

      def line(record)
        {
          product_code: record.product_code,
          product_name: record.product_name,
          sales_code: record.sales_code,
          sku: record.sku,
          color: record.color,
          size: record.size,
          quantity: record.quantity,
          unit_price: record.unit_price,
          tax_rate: record.tax_rate,
          amount_excluding_tax: record.amount_excluding_tax,
          tax_amount: record.tax_amount,
          amount_including_tax: record.amount_including_tax
        }
      end
    end
  end
end
