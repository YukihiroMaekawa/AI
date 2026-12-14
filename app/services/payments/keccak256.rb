# frozen_string_literal: true

# Keccak-256（TRON/Ethereum のアドレス導出で使うハッシュ）。
# OpenSSL の SHA3-256 はパディングが異なり別物なので、純 Ruby で実装する。
# 追加 gem を入れないための最小実装で、用途は公開鍵（64バイト）の
# ハッシュ化だけに限る。
class Payments::Keccak256
  MASK = (1 << 64) - 1
  RATE = 136 # 1088 bit（容量 512 bit）
  ROUND_CONSTANTS = [
    0x0000000000000001, 0x0000000000008082, 0x800000000000808a, 0x8000000080008000,
    0x000000000000808b, 0x0000000080000001, 0x8000000080008081, 0x8000000000008009,
    0x000000000000008a, 0x0000000000000088, 0x0000000080008009, 0x000000008000000a,
    0x000000008000808b, 0x800000000000008b, 0x8000000000008089, 0x8000000000008003,
    0x8000000000008002, 0x8000000000000080, 0x000000000000800a, 0x800000008000000a,
    0x8000000080008081, 0x8000000000008080, 0x0000000080000001, 0x8000000080008008
  ].freeze
  ROTATION_OFFSETS = [
    [ 0, 36, 3, 41, 18 ], [ 1, 44, 10, 45, 2 ], [ 62, 6, 43, 15, 61 ],
    [ 28, 55, 25, 21, 56 ], [ 27, 20, 39, 8, 14 ]
  ].freeze

  def self.digest(data)
    new.digest(data)
  end

  def digest(data)
    state = Array.new(25, 0)
    padded_blocks(data).each do |block|
      absorb(state, block)
      permute(state)
    end
    squeeze(state)
  end

  private

  # Keccak のパディング（0x01 ... 0x80）。SHA3 の 0x06 とは異なる
  def padded_blocks(data)
    padded = data.b.dup
    padded << "\x01".b
    padded << "\x00".b * ((RATE - (padded.bytesize % RATE)) % RATE)
    padded.setbyte(padded.bytesize - 1, padded.getbyte(padded.bytesize - 1) | 0x80)
    padded.bytes.each_slice(RATE).to_a
  end

  def absorb(state, block)
    block.each_slice(8).with_index do |lane_bytes, index|
      lane = lane_bytes.each_with_index.sum { |byte, offset| byte << (8 * offset) }
      state[index] ^= lane
    end
  end

  def squeeze(state)
    out = +"".b
    state.each do |lane|
      8.times { |offset| out << ((lane >> (8 * offset)) & 0xff) }
    end
    out[0, 32]
  end

  def permute(state)
    ROUND_CONSTANTS.each do |round_constant|
      theta(state)
      rho_pi(state)
      chi(state)
      state[0] ^= round_constant
    end
  end

  def theta(state)
    columns = (0..4).map { |x| state[x] ^ state[x + 5] ^ state[x + 10] ^ state[x + 15] ^ state[x + 20] }
    deltas = (0..4).map { |x| columns[(x - 1) % 5] ^ rotate_left(columns[(x + 1) % 5], 1) }
    5.times { |x| 5.times { |y| state[x + 5 * y] ^= deltas[x] } }
  end

  def rho_pi(state)
    moved = Array.new(25, 0)
    5.times do |x|
      5.times do |y|
        moved[y + 5 * ((2 * x + 3 * y) % 5)] = rotate_left(state[x + 5 * y], ROTATION_OFFSETS[x][y])
      end
    end
    state.replace(moved)
  end

  def chi(state)
    source = state.dup
    5.times do |x|
      5.times do |y|
        state[x + 5 * y] =
          source[x + 5 * y] ^ ((~source[(x + 1) % 5 + 5 * y]) & source[(x + 2) % 5 + 5 * y]) & MASK
      end
    end
  end

  def rotate_left(value, bits)
    return value if bits.zero?

    ((value << bits) | (value >> (64 - bits))) & MASK
  end
end
