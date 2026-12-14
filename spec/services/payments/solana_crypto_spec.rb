# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Solana暗号まわり（Base58・アドレス・署名・ATA導出）" do
  # RFC 8032 のテストベクトル（シード→公開鍵）
  let(:seed_hex) { "9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60" }
  let(:public_key_hex) { "d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a" }
  let(:known_address) { "FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z" }

  it "Base58 は先頭ゼロバイトを 1 として往復できる" do
    bytes = "\x00\x00abc".b
    expect(Payments::Base58.encode(bytes)).to eq("11ZiCa")
    expect(Payments::Base58.decode("11ZiCa")).to eq(bytes)
    expect(Payments::Base58.decode("0OIl")).to be_nil
    expect(Payments::Base58.decode("")).to be_nil
    expect(Payments::Base58.decode(nil)).to be_nil
  end

  it "シードから既知の公開鍵とアドレスを導出する" do
    signer = Payments::SolanaSigner.new(seed_hex)
    expect(signer.public_key.unpack1("H*")).to eq(public_key_hex)
    expect(signer.address).to eq(known_address)
  end

  it "64バイト秘密鍵の Base58 形式と JSON 配列形式も受け付ける" do
    secret = [ seed_hex ].pack("H*") + [ public_key_hex ].pack("H*")
    expect(Payments::SolanaSigner.new(Payments::Base58.encode(secret)).address).to eq(known_address)
    expect(Payments::SolanaSigner.new(JSON.generate(secret.bytes)).address).to eq(known_address)
  end

  it "署名は64バイトで公開鍵で検証できる" do
    signer = Payments::SolanaSigner.new(seed_hex)
    signature = signer.sign("message")
    expect(signature.bytesize).to eq(64)
    public_key = OpenSSL::PKey.new_raw_public_key("ED25519", signer.public_key)
    expect(public_key.verify(nil, signature, "message")).to be(true)
  end

  it "不正な秘密鍵は例外になる" do
    expect { Payments::SolanaSigner.new("xyz") }
      .to raise_error(Payments::SolanaSigner::InvalidPrivateKey)
    expect { Payments::SolanaSigner.new(nil) }
      .to raise_error(Payments::SolanaSigner::InvalidPrivateKey)
    mismatched = [ seed_hex ].pack("H*") + ("\x00".b * 32)
    expect { Payments::SolanaSigner.new(Payments::Base58.encode(mismatched)) }
      .to raise_error(Payments::SolanaSigner::InvalidPrivateKey)
  end

  it "正しいSolanaアドレスを有効と判定し、32バイトへ復号できる" do
    expect(Payments::SolanaAddress.valid?(known_address)).to be(true)
    expect(Payments::SolanaAddress.decode(known_address).unpack1("H*")).to eq(public_key_hex)
    expect(Payments::SolanaAddress.valid?("11111111111111111111111111111111")).to be(true)
  end

  it "短い文字列や別形式を無効と判定する" do
    expect(Payments::SolanaAddress.valid?("abc")).to be(false)
    expect(Payments::SolanaAddress.valid?("0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf")).to be(false)
    expect(Payments::SolanaAddress.valid?("")).to be(false)
    expect(Payments::SolanaAddress.valid?(nil)).to be(false)
  end

  it "Associated Token Account アドレスを導出する" do
    ata = Payments::SolanaAddress.associated_token_address(
      owner: known_address, mint: Payments::SolanaUsdcPaymentTest::USDC_MINT_ADDRESS
    )
    # 公式ライブラリ（@solana/spl-token）の導出結果と一致する値
    expect(ata).to eq("rzt9oAGrec4hCEWFF3dDdme1kcuxX6UHPfLgAD6wf3a")
    expect(Payments::SolanaAddress.valid?(ata)).to be(true)
  end
end
