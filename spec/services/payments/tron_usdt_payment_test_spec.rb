# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::TronUsdtPaymentTest do
  let(:client) { instance_double(Payments::TronTestnetClient) }
  let(:private_key) { "#{'0' * 63}1" }
  let(:address) { "TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf" }
  let(:transaction) do
    payload = Payments::TronAddress.decode(address)
    data_hex = described_class::TRANSFER_SELECTOR +
               ("0" * 24) + payload[1..].unpack1("H*") + format("%064x", 1_000_000)
    TronTransactionBuilder.build(
      owner_address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC",
      contract_address: described_class::USDT_CONTRACT_ADDRESS,
      data_hex: data_hex,
      fee_limit: described_class::FEE_LIMIT_SUN
    )
  end

  def call(address: self.address, private_key: self.private_key)
    described_class.call(address: address, client: client, private_key: private_key)
  end

  it "送金に成功したらトランザクションハッシュを返す" do
    allow(client).to receive(:trigger_transfer)
      .and_return({ "result" => { "result" => true }, "transaction" => transaction })
    allow(client).to receive(:broadcast) do |signed|
      expect(signed["signature"].first.length).to eq(130)
      { "result" => true, "txid" => "ab" * 32 }
    end

    result = call
    expect(result.success?).to be(true)
    # 取引IDはノードの返値ではなく署名前に検証した txID が正
    expect(result.tx_id).to eq(transaction["txID"])
    expect(client).to have_received(:trigger_transfer).with(
      hash_including(
        owner_address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC",
        contract_address: described_class::USDT_CONTRACT_ADDRESS,
        fee_limit: described_class::FEE_LIMIT_SUN
      )
    )
  end

  it "宛先と金額をABIパラメータへ組み立てる" do
    allow(client).to receive(:trigger_transfer)
      .and_return({ "result" => { "result" => true }, "transaction" => transaction })
    allow(client).to receive(:broadcast).and_return({ "result" => true, "txid" => "ab" * 32 })

    call
    expect(client).to have_received(:trigger_transfer).with(
      hash_including(parameter: end_with(format("%064x", 1_000_000)))
    )
  end

  it "アドレス未登録なら送金せず失敗を返す" do
    result = call(address: nil)
    expect(result.success?).to be(false)
    expect(result.message).to include("登録されていません")
  end

  it "形式が不正なアドレスは送金せず失敗を返す" do
    result = call(address: "invalid")
    expect(result.success?).to be(false)
    expect(result.message).to include("形式が不正")
  end

  it "秘密鍵が未設定なら送金せず失敗を返す" do
    result = call(private_key: nil)
    expect(result.success?).to be(false)
    expect(result.message).to include("TRON_TESTNET_PRIVATE_KEY")
  end

  it "秘密鍵の形式が不正なら失敗を返す" do
    result = call(private_key: "not-a-key")
    expect(result.success?).to be(false)
    expect(result.message).to include("形式が不正")
  end

  it "トランザクション作成に失敗したらノードの理由を含めて失敗を返す" do
    allow(client).to receive(:trigger_transfer).and_return(
      { "result" => { "result" => false, "message" => "CONTRACT_VALIDATE_ERROR" } }
    )
    result = call
    expect(result.success?).to be(false)
    expect(result.message).to include("CONTRACT_VALIDATE_ERROR")
  end

  it "送信が拒否されたら16進メッセージを復号して失敗を返す" do
    allow(client).to receive(:trigger_transfer)
      .and_return({ "result" => { "result" => true }, "transaction" => transaction })
    allow(client).to receive(:broadcast).and_return(
      { "result" => false, "message" => "insufficient balance".unpack1("H*") }
    )
    result = call
    expect(result.success?).to be(false)
    expect(result.tx_id).to eq(transaction["txID"])
    expect(result.message).to include("insufficient balance")
  end

  it "トランザクション作成応答の形状が不正なら署名・送信せず失敗を返す" do
    allow(client).to receive(:broadcast)
    [
      {},
      { "result" => { "result" => true }, "transaction" => "not-a-hash" },
      { "result" => "ok", "transaction" => transaction },
      { "result" => { "result" => "true" }, "transaction" => transaction },
      { "transaction" => transaction }
    ].each do |response|
      allow(client).to receive(:trigger_transfer).and_return(response)

      result = call
      expect(result.success?).to be(false)
      expect(result.tx_id).to be_nil
    end
    expect(client).not_to have_received(:broadcast)
  end

  it "ノードのエラーメッセージが文字列でなくても例外を漏らさない" do
    allow(client).to receive(:trigger_transfer).and_return(
      { "result" => { "result" => false, "message" => { "code" => 1 } },
        "message" => [ "boom" ] }
    )

    result = call
    expect(result.success?).to be(false)
    expect(result.message).to include("トランザクションを作成できませんでした")
  end

  it "broadcast自体が失敗したら取引ID付きで再送前の確認を促す" do
    allow(client).to receive(:trigger_transfer)
      .and_return({ "result" => { "result" => true }, "transaction" => transaction })
    allow(client).to receive(:broadcast)
      .and_raise(Payments::TronTestnetClient::Error, "応答を読み取れませんでした")

    result = call
    expect(result.success?).to be(false)
    expect(result.tx_id).to eq(transaction["txID"])
    expect(result.message).to include("応答を読み取れませんでした")
    expect(result.message).to include("再送前に取引IDで着金を確認")
  end

  it "broadcast応答にresultが無ければ結果不明として取引IDを返す" do
    allow(client).to receive(:trigger_transfer)
      .and_return({ "result" => { "result" => true }, "transaction" => transaction })
    allow(client).to receive(:broadcast).and_return({ "txid" => "ab" * 32 })

    result = call
    expect(result.success?).to be(false)
    expect(result.tx_id).to eq(transaction["txID"])
    expect(result.message).to include("再送前に取引IDで着金を確認")
  end

  it "ノードが別送金のトランザクションを返したら署名・送信せず失敗を返す" do
    other = Payments::TronAddress.encode("\x41".b + ("\x44".b * 20))
    payload = Payments::TronAddress.decode(other)
    tampered = TronTransactionBuilder.build(
      owner_address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC",
      contract_address: described_class::USDT_CONTRACT_ADDRESS,
      data_hex: described_class::TRANSFER_SELECTOR +
                ("0" * 24) + payload[1..].unpack1("H*") + format("%064x", 1_000_000),
      fee_limit: described_class::FEE_LIMIT_SUN
    )
    allow(client).to receive(:trigger_transfer)
      .and_return({ "result" => { "result" => true }, "transaction" => tampered })
    allow(client).to receive(:broadcast)

    result = call
    expect(result.success?).to be(false)
    expect(result.message).to include("一致しない")
    expect(client).not_to have_received(:broadcast)
  end

  it "通信エラーは失敗として返す" do
    allow(client).to receive(:trigger_transfer)
      .and_raise(Payments::TronTestnetClient::Error, "接続できませんでした")
    result = call
    expect(result.success?).to be(false)
    expect(result.message).to eq("接続できませんでした")
  end
end
