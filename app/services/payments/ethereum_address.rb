# frozen_string_literal: true

# Ethereum アドレス（0x＋16進40文字）の検証・変換。
# 大文字小文字が混ざる場合は EIP-55 チェックサム形式として検証し、
# 全て小文字／全て大文字の場合はチェックサムなしとして受け付ける。
class Payments::EthereumAddress
  FORMAT = /\A0x[0-9a-fA-F]{40}\z/

  class << self
    def valid?(address)
      return false unless address.is_a?(String) && address.match?(FORMAT)

      hex = address[2..]
      return true if hex == hex.downcase || hex == hex.upcase

      address == checksummed(address)
    end

    # 公開鍵（非圧縮形式 65バイト、先頭 0x04）から
    # EIP-55 チェックサム形式のアドレスを導出する
    def from_public_key(uncompressed_public_key)
      hash = Payments::Keccak256.digest(uncompressed_public_key[1..])
      checksummed("0x#{hash[-20..].unpack1('H*')}")
    end

    # 任意の大文字小文字表記を EIP-55 チェックサム形式へ寄せる
    def checksummed(address)
      hex = address.to_s.sub(/\A0x/i, "").downcase
      hash_hex = Payments::Keccak256.digest(hex).unpack1("H*")
      body = hex.chars.each_with_index.map do |char, index|
        hash_hex[index].to_i(16) >= 8 ? char.upcase : char
      end.join
      "0x#{body}"
    end
  end
end
