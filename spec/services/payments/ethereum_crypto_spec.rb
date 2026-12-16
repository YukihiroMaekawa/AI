# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Ethereum暗号まわり（アドレス・署名）" do
  # 秘密鍵1に対応する既知のアドレス
  let(:known_address) { "0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf" }
  let(:private_key_one) { "#{'0' * 63}1" }

  it "秘密鍵から既知のアドレスを導出する" do
    expect(Payments::EthereumSigner.new(private_key_one).address).to eq(known_address)
  end

  it "EIP-55チェックサム形式と全小文字・全大文字を有効と判定する" do
    expect(Payments::EthereumAddress.valid?(known_address)).to be(true)
    expect(Payments::EthereumAddress.valid?(known_address.downcase)).to be(true)
    expect(Payments::EthereumAddress.valid?("0x#{known_address[2..].upcase}")).to be(true)
  end

  it "チェックサムが壊れたアドレスや別形式を無効と判定する" do
    expect(Payments::EthereumAddress.valid?("0x7E5F4552091A69125d5DfCb7b8C2659029395BdF")).to be(false)
    expect(Payments::EthereumAddress.valid?("TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")).to be(false)
    expect(Payments::EthereumAddress.valid?("0x1234")).to be(false)
    expect(Payments::EthereumAddress.valid?("")).to be(false)
    expect(Payments::EthereumAddress.valid?(nil)).to be(false)
  end

  it "EIP-155形式の署名済みトランザクションを作る" do
    signer = Payments::EthereumSigner.new("46" * 32)
    raw = signer.sign_transaction(
      nonce: 9, gas_price: 20_000_000_000, gas_limit: 21_000,
      to: [ "3535353535353535353535353535353535353535" ].pack("H*"),
      value: 10**18, data: "".b, chain_id: 1
    )
    # ECDSAのkはランダムなため署名値は毎回変わる。
    # 未署名部分（nonce〜data）とv（chain_id*2+35 or 36 = 0x25/0x26）を固定する。
    # 先頭のRLPリスト長（f86c）は、r/sの先頭ゼロが落ちて短くなると
    # その分だけ減る（f86b / f86a）ため、長さの1バイトは固定しない
    expect(raw).to match(
      /\A0xf86[abc]098504a817c800825208943535353535353535353535353535353535353535880de0b6b3a764000080/
    )
    expect(raw[88, 2]).to be_in(%w[25 26])
    # r/sの先頭ゼロが落ちる分だけ短くなることがある
    expect(raw.length).to be_between(216, 222)
  end

  it "不正な秘密鍵は例外になる" do
    expect { Payments::EthereumSigner.new("xyz") }
      .to raise_error(Payments::EthereumSigner::InvalidPrivateKey)
    expect { Payments::EthereumSigner.new("0" * 64) }
      .to raise_error(Payments::EthereumSigner::InvalidPrivateKey)
  end
end
