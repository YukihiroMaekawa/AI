# frozen_string_literal: true

# 仕入先の支払い先（通貨＋アドレス）。ネットワークはアドレス形式から
# 判定して内部にだけ持ち、画面には出さない。
# アドレスの変更は監査ログに残す（支払い先のすり替えを追跡するため）。
class SupplierPaymentDestination < ApplicationRecord
  include AuditLoggable

  belongs_to :supplier

  validates :currency, inclusion: { in: Payments::AddressFormat::CURRENCIES }
  validates :address, presence: true,
            uniqueness: { scope: %i[supplier_id currency],
                          message: "は同じ通貨で既に登録されています" }
  validate :supported_combination

  before_validation do
    self.currency = currency.to_s.strip.upcase.presence
    self.address = address.to_s.strip.presence
    self.network = Payments::AddressFormat.network_for(address)
  end

  scope :ordered, -> { order(:currency, :id) }

  # 一覧表示用ラベル（通貨とアドレスの頭尾だけ。ネットワーク名は出さない）
  def label
    "#{currency} ・ #{address[0, 4]}…#{address[-4..]}"
  end

  private

  def supported_combination
    return if address.blank?
    return if Payments::AddressFormat.supported?(currency: currency, network: network)

    errors.add(:address, "は対応していない形式か、通貨との組み合わせが合っていません")
  end
end
