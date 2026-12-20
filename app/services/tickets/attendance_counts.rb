# frozen_string_literal: true

module Tickets
  class AttendanceCounts
    def self.call
      counts = TicketIssuance.joins(
        order_line: { product_variant: { product: :product_plan } }
      ).where(
        issuance_method: "qr",
        product_plans: { sales_type: "ticket", ticket_issuance_method: "qr" }
      ).where.not(checked_in_at: nil).group("products.id").count

      Product.joins(:product_plan)
             .where(product_plans: { sales_type: "ticket", ticket_issuance_method: "qr" })
             .includes(:venue).order(:code).map do |product|
        {
          product_code: product.code,
          product_name: product.name,
          venue_name: product.venue.name,
          checked_in_count: counts.fetch(product.id, 0)
        }
      end
    end
  end
end
