# frozen_string_literal: true

# 支払いアドレスの形式からネットワークを判定する。
# 利用者は通貨とアドレスだけを登録し、どのネットワークかは
# システム側の都合として画面に出さない。
class Payments::AddressFormat
  # 対応する通貨とネットワークの組み合わせ（支払いテストで送金できる形）
  SUPPORTED = {
    "tron" => %w[USDT],
    "solana" => %w[USDC],
    "ethereum" => %w[USDT USDC]
  }.freeze

  CURRENCIES = %w[USDT USDC].freeze

  class << self
    # アドレス形式からネットワーク名を返す。判定できなければ nil
    def network_for(address)
      value = address.to_s.strip
      return "ethereum" if Payments::EthereumAddress.valid?(value)
      return "tron" if Payments::TronAddress.valid?(value)
      return "solana" if Payments::SolanaAddress.valid?(value)

      nil
    end

    def supported?(currency:, network:)
      SUPPORTED.fetch(network, []).include?(currency)
    end
  end
end
