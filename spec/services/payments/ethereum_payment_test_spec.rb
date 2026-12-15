# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::EthereumPaymentTest do
  let(:client) { instance_double(Payments::EthereumSepoliaClient) }
  let(:private_key) { "#{'0' * 63}1" }
  let(:address) { "0x3535353535353535353535353535353535353535" }
  let(:tx_hash) { "0x#{"ab" * 32}" }

  def call(token: "USDC", address: self.address, private_key: self.private_key)
    described_class.call(address: address, token: token, client: client,
                         private_key: private_key, receipt_poll_interval: 0)
  end

  def stub_successful_send(receipt: { "status" => "0x1" }, gas_price: 1_000_000_000)
    allow(client).to receive(:chain_id).and_return(described_class::CHAIN_ID)
    allow(client).to receive(:transaction_count).and_return(3)
    allow(client).to receive(:gas_price).and_return(gas_price)
    allow(client).to receive(:send_raw_transaction).and_return(tx_hash)
    allow(client).to receive(:transaction_receipt).and_return(receipt)
  end

  # 取引IDはRPCの返値ではなく署名済みトランザクションから算出される
  def local_tx_hash_of_sent_transaction
    raw = nil
    expect(client).to have_received(:send_raw_transaction) { |sent| raw = sent }
    "0x#{Payments::Keccak256.digest([ raw[2..] ].pack('H*')).unpack1('H*')}"
  end

  it "USDC送金に成功したらトランザクションハッシュを返す" do
    stub_successful_send

    result = call
    expect(result.success?).to be(true)
    expect(result.tx_id).to eq(local_tx_hash_of_sent_transaction)
    expect(result.tx_id).not_to eq(tx_hash)
    expect(result.message).to include("1 USDC")
    expect(client).to have_received(:transaction_count)
      .with("0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf")
    expect(client).to have_received(:send_raw_transaction) do |raw|
      expect(raw).to start_with("0x")
      # USDCコントラクトアドレスとtransferセレクタ（a9059cbb）が含まれる
      expect(raw.downcase).to include(described_class::TOKENS["USDC"][2..].downcase)
      expect(raw).to include("a9059cbb")
    end
  end

  it "USDTも送金できる" do
    stub_successful_send

    result = call(token: "USDT")
    expect(result.success?).to be(true)
    expect(result.message).to include("1 USDT")
    expect(client).to have_received(:send_raw_transaction) do |raw|
      expect(raw.downcase).to include(described_class::TOKENS["USDT"][2..].downcase)
    end
  end

  it "レシート確認が間に合わなければ送信済みとして返す" do
    stub_successful_send(receipt: nil)

    result = call
    expect(result.success?).to be(true)
    expect(result.message).to include("着金確認中")
  end

  it "トランザクションが失敗したら失敗を返す" do
    stub_successful_send(receipt: { "status" => "0x0" })

    result = call
    expect(result.success?).to be(false)
    expect(result.tx_id).to eq(local_tx_hash_of_sent_transaction)
  end

  it "手数料総額が上限ちょうどなら送金する" do
    max_gas_price = described_class::MAX_TOTAL_FEE_WEI / described_class::GAS_LIMIT
    stub_successful_send(gas_price: max_gas_price)

    result = call
    expect(result.success?).to be(true)
    expect(client).to have_received(:send_raw_transaction)
  end

  it "手数料総額が上限を超えるガス価格では署名・送信せず失敗を返す" do
    max_gas_price = described_class::MAX_TOTAL_FEE_WEI / described_class::GAS_LIMIT
    stub_successful_send(gas_price: max_gas_price + 1)
    allow(client).to receive(:send_raw_transaction)

    result = call
    expect(result.success?).to be(false)
    expect(result.tx_id).to be_nil
    expect(result.message).to include("手数料上限")
    expect(client).not_to have_received(:send_raw_transaction)
  end

  it "異常に大きなガス価格でも署名・送信しない" do
    stub_successful_send(gas_price: 10**30)
    allow(client).to receive(:send_raw_transaction)

    result = call
    expect(result.success?).to be(false)
    expect(result.message).to include("手数料上限")
    expect(client).not_to have_received(:send_raw_transaction)
  end

  it "ガス価格が0以下なら異常応答として送金しない" do
    stub_successful_send(gas_price: 0)
    allow(client).to receive(:send_raw_transaction)

    result = call
    expect(result.success?).to be(false)
    expect(result.message).to include("ガス価格を取得できませんでした")
    expect(client).not_to have_received(:send_raw_transaction)
  end

  it "送信自体が失敗したら取引ID付きで再送前の確認を促す" do
    stub_successful_send
    allow(client).to receive(:send_raw_transaction)
      .and_raise(Payments::EthereumSepoliaClient::Error, "応答を読み取れませんでした")

    result = call
    expect(result.success?).to be(false)
    expect(result.tx_id).to match(/\A0x[0-9a-f]{64}\z/)
    expect(result.message).to include("応答を読み取れませんでした")
    expect(result.message).to include("再送前に取引IDで着金を確認")
  end

  it "レシート取得が失敗したら送信済み（確認不可）として取引IDを返す" do
    stub_successful_send
    allow(client).to receive(:transaction_receipt)
      .and_raise(Payments::EthereumSepoliaClient::Error, "応答を読み取れませんでした")

    result = call
    expect(result.success?).to be(true)
    expect(result.tx_id).to eq(local_tx_hash_of_sent_transaction)
    expect(result.message).to include("着金確認ができませんでした")
  end

  it "アドレス未登録なら送金せず失敗を返す" do
    result = call(address: nil)
    expect(result.success?).to be(false)
    expect(result.message).to include("登録されていません")
  end

  it "アドレス形式が不正なら失敗を返す" do
    result = call(address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")
    expect(result.success?).to be(false)
    expect(result.message).to include("形式が不正")
  end

  it "対応していないトークンは失敗を返す" do
    result = call(token: "DAI")
    expect(result.success?).to be(false)
    expect(result.message).to include("対応していないトークン")
  end

  it "秘密鍵が未設定なら送金せず失敗を返す" do
    result = call(private_key: nil)
    expect(result.success?).to be(false)
    expect(result.message).to include("ETHEREUM_SEPOLIA_PRIVATE_KEY")
  end

  it "秘密鍵の形式が不正なら失敗を返す" do
    result = call(private_key: "not-a-key")
    expect(result.success?).to be(false)
    expect(result.message).to include("形式が不正")
  end

  it "接続先がSepoliaでなければ送金しない" do
    allow(client).to receive(:chain_id).and_return(1)
    allow(client).to receive(:send_raw_transaction)

    result = call
    expect(result.success?).to be(false)
    expect(result.message).to include("Sepolia")
    expect(client).not_to have_received(:send_raw_transaction)
  end

  it "通信エラーは失敗として返す" do
    allow(client).to receive(:chain_id)
      .and_raise(Payments::EthereumSepoliaClient::Error, "接続できませんでした")

    result = call
    expect(result.success?).to be(false)
    expect(result.message).to eq("接続できませんでした")
  end
end
