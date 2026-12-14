# frozen_string_literal: true

require_relative "unit_helper"

# Solana 送金トランザクションの命令構築・直列化（純粋ロジック）を固定する
RSpec.describe Payments::SolanaTransactionBuilder do
  let(:sender) { "4zMMC9srt5Ri5X14GAgXhaHii3GnPAEERYPJgZJDncDU" }
  let(:destination) { "FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z" }
  let(:mint) { "EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v" }
  let(:blockhash) { "11111111111111111111111111111111" }

  def build(create_destination_ata: false)
    described_class.new(
      sender_address: sender,
      destination_address: destination,
      mint_address: mint,
      amount_units: 1_000_000,
      decimals: 6,
      create_destination_ata: create_destination_ata
    ).message(blockhash: blockhash)
  end

  it "ヘッダーは署名者1・読み取り専用署名者0で始まる" do
    expect(build.bytes.first(2)).to eq([ 1, 0 ])
  end

  it "署名者（送金元）がアカウントキーの先頭に来る" do
    message = build
    key_count = message.getbyte(3)
    first_key = message[4, 32]
    expect(key_count).to be > 1
    expect(first_key).to eq(Payments::SolanaAddress.decode(sender))
  end

  it "transferChecked の命令データ（12 + 金額u64 + 小数桁）を含む" do
    expect(build).to include([ 12 ].pack("C") + [ 1_000_000 ].pack("Q<") + [ 6 ].pack("C"))
  end

  it "宛先ATA作成が不要なら ATA プログラムを含まない" do
    ata_program = Payments::SolanaAddress.decode(
      Payments::SolanaAddress::ASSOCIATED_TOKEN_PROGRAM_ID
    )
    expect(build(create_destination_ata: false)).not_to include(ata_program)
  end

  it "宛先ATA作成が必要なら作成命令（CreateIdempotent）も含める" do
    message = build(create_destination_ata: true)
    ata_program = Payments::SolanaAddress.decode(
      Payments::SolanaAddress::ASSOCIATED_TOKEN_PROGRAM_ID
    )
    expect(message).to include(ata_program)
    expect(message.bytesize).to be > build(create_destination_ata: false).bytesize
  end

  it "同じ入力からは同じバイト列が決まる" do
    expect(build).to eq(build)
  end

  it "assemble は署名数1＋署名＋メッセージの形にする" do
    signature = "s" * 64
    assembled = described_class.assemble(signature: signature, message: "msg")
    expect(assembled).to eq([ 1 ].pack("C") + signature + "msg")
  end

  it "compact_length は compact-u16 で符号化する" do
    expect(described_class.compact_length(0)).to eq([ 0 ].pack("C"))
    expect(described_class.compact_length(127)).to eq([ 127 ].pack("C"))
    expect(described_class.compact_length(128)).to eq([ 0x80, 0x01 ].pack("C*"))
    expect(described_class.compact_length(16_384)).to eq([ 0x80, 0x80, 0x01 ].pack("C*"))
  end
end
