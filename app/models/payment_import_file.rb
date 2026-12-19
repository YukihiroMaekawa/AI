# frozen_string_literal: true

# 取り込み済みファイルの台帳。オブジェクトキーの一意制約で、
# 定期実行時に同じファイルをバッチ投入しない。
class PaymentImportFile < ApplicationRecord
  belongs_to :batch_run, optional: true

  validates :object_key, presence: true, uniqueness: true
  validates :payment_method, presence: true,
                             inclusion: { in: PaymentReceipt::PAYMENT_METHODS.keys }

  has_many :payment_import_rows, dependent: :destroy
end
