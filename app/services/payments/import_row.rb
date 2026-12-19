# frozen_string_literal: true

# 1行の入金データを検証・登録し、失敗理由を再実行可能な行に保存する。
class Payments::ImportRow
  class InvalidRow < StandardError; end

  def self.call(row)
    new(row).call
  end

  def initialize(row)
    @row = row
  end

  def call
    return if @row.status == "imported"

    ActiveRecord::Base.transaction do
      attrs = receipt_attributes
      if PaymentReceipt.exists?(unique_key: attrs[:unique_key])
        raise InvalidRow, "一意キーが既に取り込まれています"
      end

      receipt = PaymentReceipt.new(attrs)
      Payments::ReconcileReceipt.call(receipt: receipt)
      receipt.save!
      @row.update!(status: "imported", payment_receipt: receipt, error_message: nil)
      nil
    end
  rescue InvalidRow, ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique => error
    message = error.is_a?(ActiveRecord::RecordInvalid) ?
      error.record.errors.full_messages.to_sentence : error.message
    @row.update!(status: "failed", error_message: message)
    raise BatchJob::ItemFailure, message
  end

  private

  def receipt_attributes
    raw_data = @row.raw_data.stringify_keys
    unique_key = raw_data["unique_key"].to_s.strip
    order_number = raw_data["order_number"].to_s.strip
    amount = parse_amount(raw_data["amount"])
    received_at = parse_received_at(raw_data["received_at"])

    raise InvalidRow, "一意キーが空です" if unique_key.blank?
    raise InvalidRow, "注文番号が空です" if order_number.blank?
    raise InvalidRow, "入金日は正しい日時を指定してください" unless received_at

    {
      unique_key: unique_key,
      order_number: order_number,
      amount: amount,
      received_at: received_at,
      payment_method: @row.payment_method
    }
  end

  def parse_amount(value)
    amount = Integer(value, 10)
    unless amount.between?(1, PaymentReceipt::MAX_AMOUNT)
      raise InvalidRow,
            "金額は1〜#{PaymentReceipt::MAX_AMOUNT}円の範囲で指定してください"
    end

    amount
  rescue ArgumentError, TypeError
    raise InvalidRow, "金額は整数で指定してください"
  end

  def parse_received_at(value)
    Time.zone.parse(value.to_s)
  rescue ArgumentError
    raise InvalidRow, "入金日は正しい日時を指定してください"
  end
end
