# frozen_string_literal: true

# Base58（Bitcoinアルファベット）の符号化・復号。
# TRONアドレス（Base58Check）とSolanaアドレス（生の32バイト）で共用する。
class Payments::Base58
  ALPHABET = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"

  class << self
    def encode(bytes)
      leading_zeros = bytes.bytes.take_while(&:zero?).size
      number = bytes.unpack1("H*").to_i(16)
      encoded = +""
      while number.positive?
        number, remainder = number.divmod(58)
        encoded.prepend(ALPHABET[remainder])
      end
      ("1" * leading_zeros) + encoded
    end

    # 不正な文字があれば nil。先頭の "1" はゼロバイトとして復元する
    def decode(string)
      return nil unless string.is_a?(String) && !string.empty?

      number = 0
      string.each_char do |char|
        digit = ALPHABET.index(char)
        return nil unless digit

        number = number * 58 + digit
      end
      leading_zeros = string.each_char.take_while { |char| char == "1" }.size
      hex = number.to_s(16)
      hex = "0#{hex}" if hex.length.odd?
      body = number.zero? ? "".b : [ hex ].pack("H*")
      ("\x00".b * leading_zeros) + body
    end
  end
end
