# frozen_string_literal: true

require "rails_helper"

RSpec.describe "TRON暗号まわり（Keccak・アドレス・署名）" do
  # 秘密鍵1に対応する既知のアドレス（公開鍵 0x79be667e... の導出結果）
  let(:known_address) { "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC" }
  let(:private_key_one) { "#{'0' * 63}1" }

  it "Keccak-256 が既知のテストベクトルと一致する" do
    expect(Payments::Keccak256.digest("").unpack1("H*"))
      .to eq("c5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470")
    expect(Payments::Keccak256.digest("abc").unpack1("H*"))
      .to eq("4e03657aea45a94fc7d47ba826c8d667c0d1e6e33a64a036ec44f58fa12d6c45")
  end

  it "秘密鍵から既知のアドレスを導出する" do
    expect(Payments::TronSigner.new(private_key_one).address).to eq(known_address)
  end

  it "正しいTRONアドレスを有効と判定し、ペイロードへ復号できる" do
    expect(Payments::TronAddress.valid?(known_address)).to be(true)
    expect(Payments::TronAddress.decode(known_address).unpack1("H*"))
      .to eq("417e5f4552091a69125d5dfcb7b8c2659029395bdf")
  end

  it "チェックサムが壊れたアドレスや別形式を無効と判定する" do
    expect(Payments::TronAddress.valid?("TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HD")).to be(false)
    expect(Payments::TronAddress.valid?("0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf")).to be(false)
    expect(Payments::TronAddress.valid?("")).to be(false)
    expect(Payments::TronAddress.valid?(nil)).to be(false)
  end

  it "署名は65バイトで、vは0か1、sはlow-s形式になる" do
    signer = Payments::TronSigner.new(private_key_one)
    signature = signer.sign(Digest::SHA256.hexdigest("test"))
    expect(signature.length).to eq(130)
    expect(signature[-2..]).to be_in(%w[00 01])
    s = signature[64, 64].to_i(16)
    expect(s).to be <= Payments::TronSigner::CURVE_ORDER / 2
  end

  it "不正な秘密鍵は例外になる" do
    expect { Payments::TronSigner.new("xyz") }
      .to raise_error(Payments::TronSigner::InvalidPrivateKey)
    expect { Payments::TronSigner.new("0" * 64) }
      .to raise_error(Payments::TronSigner::InvalidPrivateKey)
  end
end
