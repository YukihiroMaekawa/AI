# frozen_string_literal: true

class PaymentReceiptsController < ApplicationController
  def index
    receipts, pagination = paginate(
      PaymentReceipt.filtered(**filter_params_for(PaymentReceipt))
                    .includes(:order)
    )

    render inertia: "payment_receipts/index", props: {
      receipts: receipts.map { |receipt| serialize(receipt) },
      pagination: pagination,
      filters: filter_params_for(PaymentReceipt),
      payment_methods: PaymentReceipt.payment_method_options,
      match_statuses: PaymentReceipt.match_status_options
    }
  end

  private

  def serialize(receipt)
    {
      id: receipt.id,
      unique_key: receipt.unique_key,
      order_number: receipt.order_number,
      order_url: receipt.order && edit_order_path(receipt.order),
      amount_label: helpers.number_to_currency(receipt.amount, unit: "¥", precision: 0),
      received_at_label: receipt.received_at.in_time_zone.strftime("%Y-%m-%d %H:%M"),
      payment_method_label: receipt.payment_method_label,
      match_status_label: receipt.match_status_label,
      match_reason_label: receipt.match_reason_label
    }
  end
end
