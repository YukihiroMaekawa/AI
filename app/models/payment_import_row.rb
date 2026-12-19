# frozen_string_literal: true

# CSVの1行ごとの処理状態。入力値を残し、失敗した行だけ再実行できる。
class PaymentImportRow < ApplicationRecord
  include AuditLoggable

  audit_excluded_attributes %i[raw_data error_message]

  belongs_to :payment_import_file
  belongs_to :batch_run
  belongs_to :payment_receipt, optional: true

  validates :line_number, numericality: { only_integer: true, greater_than: 1 }
  validates :payment_method, inclusion: { in: PaymentReceipt::PAYMENT_METHODS.keys }
  validates :status, inclusion: { in: %w[pending imported failed] }

  def label
    "#{payment_import_file.object_key}（#{line_number}行目）"
  end
end
