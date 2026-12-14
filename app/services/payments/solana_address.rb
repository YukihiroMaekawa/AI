# frozen_string_literal: true

require "digest"

# Solana アドレス（32バイトの公開鍵を Base58 符号化したもの）の検証・変換と、
# Associated Token Account（ATA）の PDA 導出。
# 仕入先の USDC 受け取りアドレスの形式チェックと、送金時の
# トークンアカウント特定に使う。
class Payments::SolanaAddress
  ADDRESS_BYTES = 32
  TOKEN_PROGRAM_ID = "TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA"
  ASSOCIATED_TOKEN_PROGRAM_ID = "ATokenGPvbdGVxr1b2hvZbsiqW5xWH25efTNsLJA8knL"
  PDA_MARKER = "ProgramDerivedAddress"

  # Ed25519 の体素数と曲線定数（PDA が曲線上に無いことの判定に使う）
  FIELD_PRIME = (2**255) - 19
  CURVE_D = (-121_665 * 121_666.pow(FIELD_PRIME - 2, FIELD_PRIME)) % FIELD_PRIME

  class << self
    def valid?(address)
      !decode(address).nil?
    end

    # Base58 文字列を 32バイトへ。不正なら nil
    def decode(address)
      return nil unless address.is_a?(String)

      bytes = Payments::Base58.decode(address.strip)
      return nil unless bytes && bytes.bytesize == ADDRESS_BYTES

      bytes
    end

    def encode(bytes)
      Payments::Base58.encode(bytes)
    end

    # ウォレットアドレスとミントから Associated Token Account アドレスを導出する
    def associated_token_address(owner:, mint:)
      seeds = [ decode(owner), decode(TOKEN_PROGRAM_ID), decode(mint) ]
      encode(find_program_address(seeds, decode(ASSOCIATED_TOKEN_PROGRAM_ID)))
    end

    # PDA 導出。bump を 255 から下げ、曲線上に無いハッシュを探す
    def find_program_address(seeds, program_id)
      255.downto(0) do |bump|
        hash = Digest::SHA256.digest(seeds.join + bump.chr.b + program_id + PDA_MARKER)
        return hash unless on_curve?(hash)
      end
      raise ArgumentError, "PDAを導出できませんでした"
    end

    private

    # 圧縮形式の点が Ed25519 曲線上にあるか。
    # x^2 = (y^2 - 1) / (d*y^2 + 1) を満たす x が存在するかで判定する
    def on_curve?(bytes)
      # リトルエンディアンの下位255ビットが y 座標（最上位ビットは x の符号）
      y = bytes.reverse.unpack1("H*").to_i(16) & ((1 << 255) - 1)
      return false if y >= FIELD_PRIME

      y_squared = (y * y) % FIELD_PRIME
      numerator = (y_squared - 1) % FIELD_PRIME
      denominator = (CURVE_D * y_squared + 1) % FIELD_PRIME
      return false if denominator.zero?

      x_squared = numerator * denominator.pow(FIELD_PRIME - 2, FIELD_PRIME) % FIELD_PRIME
      # ルジャンドル記号が 1（平方剰余）か、x=0 のときだけ曲線上にある
      x_squared.zero? || x_squared.pow((FIELD_PRIME - 1) / 2, FIELD_PRIME) == 1
    end
  end
end
