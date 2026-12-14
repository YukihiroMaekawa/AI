# frozen_string_literal: true

require "openssl"

# TRON トランザクションの署名（secp256k1 ECDSA）。
# 署名対象は txID（raw_data の SHA-256）で、署名は r＋s＋v の65バイト。
# 秘密鍵は呼び出し側が環境変数から渡す。ここでは保持しない。
class Payments::TronSigner
  CURVE_ORDER = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141
  FIELD_PRIME = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEFFFFFC2F

  class InvalidPrivateKey < StandardError; end

  def initialize(private_key_hex)
    @key = build_key(private_key_hex)
  end

  # 秘密鍵に対応する送金元アドレス（全仕入先共通の擬似アドレス）
  def address
    @address ||= Payments::TronAddress.from_public_key(uncompressed_public_key)
  end

  # 非圧縮形式の公開鍵（Ethereum アドレス導出でも共用する）
  def uncompressed_public_key
    @key.public_key.to_octet_string(:uncompressed)
  end

  # txID（16進文字列）に署名し、署名の16進文字列（130文字）を返す
  def sign(tx_id_hex)
    hash = [ tx_id_hex ].pack("H*")
    r, s = signature_components(hash)
    v = recovery_id(r, s, hash)
    # low-s 形式へ寄せる（TRON/Ethereum の慣行。s を反転したら v も反転）
    if s > CURVE_ORDER / 2
      s = CURVE_ORDER - s
      v ^= 1
    end
    format("%064x%064x%02x", r, s, v)
  end

  private

  def build_key(private_key_hex)
    hex = private_key_hex.to_s.strip.sub(/\A0x/, "")
    raise InvalidPrivateKey, "秘密鍵の形式が不正です" unless hex.match?(/\A[0-9a-fA-F]{64}\z/)

    value = hex.to_i(16)
    raise InvalidPrivateKey, "秘密鍵の値が不正です" if value.zero? || value >= CURVE_ORDER

    # OpenSSL 3 では鍵が不変のため、ECPrivateKey の DER から読み込む
    sequence = OpenSSL::ASN1::Sequence.new([
      OpenSSL::ASN1::Integer.new(1),
      OpenSSL::ASN1::OctetString.new([ hex ].pack("H*")),
      OpenSSL::ASN1::ASN1Data.new([ OpenSSL::ASN1::ObjectId.new("secp256k1") ], 0, :CONTEXT_SPECIFIC)
    ])
    OpenSSL::PKey::EC.new(sequence.to_der)
  end

  def signature_components(hash)
    sequence = OpenSSL::ASN1.decode(@key.dsa_sign_asn1(hash))
    [ sequence.value[0].value.to_i, sequence.value[1].value.to_i ]
  end

  # 署名から公開鍵を復元できる v（0/1）を求める。
  # Q = r^-1 (sR - zG) が自分の公開鍵と一致する方を選ぶ
  def recovery_id(r, s, hash)
    [ 0, 1 ].each do |v|
      recovered = recover_public_key(r, s, hash, v)
      return v if recovered == @key.public_key.to_octet_string(:uncompressed)
    end
    raise InvalidPrivateKey, "署名の復元に失敗しました"
  end

  def recover_public_key(r, s, hash, v)
    group = OpenSSL::PKey::EC::Group.new("secp256k1")
    r_point = point_from_x(group, r, v)
    z = hash.unpack1("H*").to_i(16) % CURVE_ORDER
    difference = r_point.mul(OpenSSL::BN.new(s))
                        .add(group.generator.mul(OpenSSL::BN.new((CURVE_ORDER - z) % CURVE_ORDER)))
    difference.mul(OpenSSL::BN.new(r.pow(CURVE_ORDER - 2, CURVE_ORDER)))
              .to_octet_string(:uncompressed)
  end

  def point_from_x(group, x, v)
    y_squared = (x.pow(3, FIELD_PRIME) + 7) % FIELD_PRIME
    y = y_squared.pow((FIELD_PRIME + 1) / 4, FIELD_PRIME)
    y = FIELD_PRIME - y if (y % 2) != v
    octet = "\x04".b + [ format("%064x%064x", x, y) ].pack("H*")
    OpenSSL::PKey::EC::Point.new(group, OpenSSL::BN.new(octet, 2))
  end
end
