# frozen_string_literal: true

# 支払いテストの共通入口。通貨とアドレスだけを受け取り、
# アドレス形式から判定したネットワークごとの実装へ振り分ける。
# 呼び出し側はチェーンを意識しない。
class Payments::PaymentTest
  AMOUNT = 1

  Result = Struct.new(:success, :tx_id, :message, keyword_init: true) do
    def success?
      success
    end
  end

  def self.call(currency:, address:)
    new(currency: currency, address: address).call
  end

  def initialize(currency:, address:)
    @currency = currency.to_s.strip.upcase
    @address = address.to_s.strip
  end

  def call
    network = Payments::AddressFormat.network_for(@address)
    return failure("支払いアドレスが登録されていません") if @address.blank?
    unless Payments::AddressFormat.supported?(currency: @currency, network: network)
      return failure("この通貨とアドレスの組み合わせには対応していません")
    end

    dispatch(network)
  end

  private

  HANDLERS = {
    "tron" => ->(currency:, address:) { Payments::TronUsdtPaymentTest.call(address: address) },
    "solana" => ->(currency:, address:) { Payments::SolanaUsdcPaymentTest.call(address: address) },
    "ethereum" => lambda { |currency:, address:|
      Payments::EthereumPaymentTest.call(address: address, token: currency)
    }
  }.freeze

  def dispatch(network)
    HANDLERS.fetch(network).call(currency: @currency, address: @address)
  end

  def failure(message)
    Result.new(success: false, tx_id: nil, message: message)
  end
end
