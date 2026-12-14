# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::PaymentTest do
  let(:result) do
    described_class::Result.new(success: true, tx_id: "tx1", message: "送金しました")
  end

  it "アドレス形式から判定して各実装へ振り分ける" do
    allow(Payments::TronUsdtPaymentTest).to receive(:call).and_return(result)
    allow(Payments::SolanaUsdcPaymentTest).to receive(:call).and_return(result)
    allow(Payments::EthereumPaymentTest).to receive(:call).and_return(result)

    described_class.call(currency: "USDT", address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")
    described_class.call(currency: "USDC",
                         address: "FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z")
    described_class.call(currency: "USDC",
                         address: "0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf")

    expect(Payments::TronUsdtPaymentTest).to have_received(:call)
      .with(address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")
    expect(Payments::SolanaUsdcPaymentTest).to have_received(:call)
      .with(address: "FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z")
    expect(Payments::EthereumPaymentTest).to have_received(:call)
      .with(address: "0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf", token: "USDC")
  end

  it "対応していない組み合わせは送金せず失敗を返す" do
    result = described_class.call(currency: "USDC",
                                  address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")
    expect(result.success?).to be(false)
    expect(result.message).to include("対応していません")
  end

  it "アドレス未登録は失敗を返す" do
    result = described_class.call(currency: "USDT", address: nil)
    expect(result.success?).to be(false)
    expect(result.message).to include("登録されていません")
  end
end
