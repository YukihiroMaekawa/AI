# frozen_string_literal: true

# Ethereum トランザクションの署名（EIP-155、レガシー形式）。
# secp256k1 ECDSA 自体は TronSigner と共用し、ここでは
# RLP エンコードとチェーンID込みの署名対象ハッシュ組み立てを担当する。
# 秘密鍵は呼び出し側が環境変数から渡す。ここでは保持しない。
class Payments::EthereumSigner
  class InvalidPrivateKey < StandardError; end

  def initialize(private_key_hex)
    @signer = Payments::TronSigner.new(private_key_hex)
  rescue Payments::TronSigner::InvalidPrivateKey => e
    raise InvalidPrivateKey, e.message
  end

  # 秘密鍵に対応する送金元アドレス（全仕入先共通の擬似アドレス）
  def address
    @address ||= Payments::EthereumAddress.from_public_key(@signer.uncompressed_public_key)
  end

  # トランザクションへ署名し、送信可能な生トランザクション（0x付き16進）を返す
  def sign_transaction(nonce:, gas_price:, gas_limit:, to:, value:, data:, chain_id:)
    fields = [ nonce, gas_price, gas_limit, to, value, data ]
    sighash = Payments::Keccak256.digest(rlp_encode(fields + [ chain_id, 0, 0 ]))
    signature = @signer.sign(sighash.unpack1("H*"))
    r = signature[0, 64].to_i(16)
    s = signature[64, 64].to_i(16)
    v = chain_id * 2 + 35 + signature[128, 2].to_i(16)
    "0x#{rlp_encode(fields + [ v, r, s ]).unpack1('H*')}"
  end

  private

  # RLP エンコード。Integer は最小バイト表現（0 は空文字列）、
  # String はバイト列、Array はリストとして扱う
  def rlp_encode(value)
    case value
    when Array
      payload = value.map { |item| rlp_encode(item) }.join
      rlp_length_prefix(payload.bytesize, 0xc0) + payload
    when Integer
      rlp_encode(value.zero? ? "".b : [ value.to_s(16).rjust((value.bit_length + 7) / 8 * 2, "0") ].pack("H*"))
    else
      bytes = value.to_s.b
      return bytes if bytes.bytesize == 1 && bytes.getbyte(0) < 0x80

      rlp_length_prefix(bytes.bytesize, 0x80) + bytes
    end
  end

  def rlp_length_prefix(length, offset)
    return (offset + length).chr.b if length <= 55

    length_bytes = [ length.to_s(16).rjust((length.bit_length + 7) / 8 * 2, "0") ].pack("H*")
    (offset + 55 + length_bytes.bytesize).chr.b + length_bytes
  end
end
