# frozen_string_literal: true

require "openssl"
require "json"

# Solana の Ed25519 署名。秘密鍵は環境変数から渡される文字列を受け取り、
# コードやリポジトリには書かない。
# 受け付ける形式: 32バイトシードの16進（64文字）、
# 64バイト秘密鍵の Base58（ウォレットの書き出し形式）、
# 64要素の JSON 配列（solana-keygen の形式）。
class Payments::SolanaSigner
  class InvalidPrivateKey < StandardError; end

  SEED_BYTES = 32
  SECRET_KEY_BYTES = 64

  def initialize(private_key)
    seed = self.class.send(:parse_seed, private_key)
    @key = OpenSSL::PKey.new_raw_private_key("ED25519", seed)
    @public_key = @key.raw_public_key
    self.class.send(:verify_public_key!, private_key, @public_key)
  rescue OpenSSL::PKey::PKeyError
    raise InvalidPrivateKey, "秘密鍵の形式が不正です"
  end

  attr_reader :public_key

  def address
    Payments::SolanaAddress.encode(@public_key)
  end

  # メッセージへ Ed25519 署名し、64バイトの署名を返す
  def sign(message)
    @key.sign(nil, message)
  end

  class << self
    private

    def parse_seed(private_key)
      bytes = parse_bytes(private_key)
      return bytes[0, SEED_BYTES] if bytes && [ SEED_BYTES, SECRET_KEY_BYTES ].include?(bytes.bytesize)

      raise InvalidPrivateKey, "秘密鍵の形式が不正です"
    end

    def parse_bytes(private_key)
      return nil unless private_key.is_a?(String)

      value = private_key.strip
      return [ value ].pack("H*") if value.match?(/\A[0-9a-fA-F]{64}\z/) || value.match?(/\A[0-9a-fA-F]{128}\z/)
      return parse_json_array(value) if value.start_with?("[")

      Payments::Base58.decode(value)
    end

    def parse_json_array(value)
      array = JSON.parse(value)
      return nil unless array.is_a?(Array) && array.all? { |byte| byte.is_a?(Integer) && byte.between?(0, 255) }

      array.pack("C*")
    rescue JSON::ParserError
      nil
    end

    # 64バイト形式の場合は後半の公開鍵がシードから導出したものと一致するか確かめる
    def verify_public_key!(private_key, public_key)
      bytes = parse_bytes(private_key)
      return unless bytes && bytes.bytesize == SECRET_KEY_BYTES
      return if bytes[SEED_BYTES, SEED_BYTES] == public_key

      raise InvalidPrivateKey, "秘密鍵の形式が不正です"
    end
  end
end
