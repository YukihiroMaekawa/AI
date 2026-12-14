# frozen_string_literal: true

require "digest"

# TRON アドレス（Base58Check、0x41 プレフィックス＋20バイト）の
# 検証・変換。仕入先の USDT 受け取りアドレスの形式チェックと、
# 送金時の ABI パラメータ組み立てに使う。
class Payments::TronAddress
  ALPHABET = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
  PREFIX = 0x41
  PAYLOAD_BYTES = 21 # プレフィックス1バイト＋アドレス20バイト
  CHECKSUM_BYTES = 4

  class << self
    def valid?(address)
      !decode(address).nil?
    end

    # Base58Check 文字列を 21バイトのペイロードへ。不正なら nil
    def decode(address)
      return nil unless address.is_a?(String) && address.match?(/\AT[1-9A-HJ-NP-Za-km-z]{33}\z/)

      bytes = base58_decode(address)
      return nil unless bytes && bytes.bytesize == PAYLOAD_BYTES + CHECKSUM_BYTES

      payload = bytes[0, PAYLOAD_BYTES]
      return nil unless payload.getbyte(0) == PREFIX
      return nil unless bytes[PAYLOAD_BYTES, CHECKSUM_BYTES] == checksum(payload)

      payload
    end

    # 21バイトのペイロードを Base58Check 文字列へ
    def encode(payload)
      base58_encode(payload + checksum(payload))
    end

    # 公開鍵（非圧縮形式 65バイト、先頭 0x04）からアドレスを導出する
    def from_public_key(uncompressed_public_key)
      hash = Payments::Keccak256.digest(uncompressed_public_key[1..])
      encode(PREFIX.chr.b + hash[-20..])
    end

    private

    def checksum(payload)
      Digest::SHA256.digest(Digest::SHA256.digest(payload))[0, CHECKSUM_BYTES]
    end

    def base58_encode(bytes)
      number = bytes.unpack1("H*").to_i(16)
      encoded = +""
      while number.positive?
        number, remainder = number.divmod(58)
        encoded.prepend(ALPHABET[remainder])
      end
      ("1" * bytes.bytes.take_while(&:zero?).size) + encoded
    end

    def base58_decode(string)
      number = 0
      string.each_char do |char|
        digit = ALPHABET.index(char)
        return nil unless digit

        number = number * 58 + digit
      end
      hex = number.to_s(16)
      hex = "0#{hex}" if hex.length.odd?
      [ hex ].pack("H*")
    end
  end
end
