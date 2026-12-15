# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::SolanaUsdcPaymentTest do
  let(:client) { instance_double(Payments::SolanaDevnetClient) }
  let(:private_key) { "9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60" }
  let(:address) { "FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z" }
  let(:sleeper) { ->(_seconds) { } }

  def call(address: self.address, private_key: self.private_key)
    described_class.call(address: address, client: client, private_key: private_key, sleeper: sleeper)
  end

  # RPCが返す署名（形式だけ正しい別物）。取引IDはローカル署名が正になる
  let(:rpc_signature) { Payments::Base58.encode("\x02".b * 64) }

  def stub_rpc(destination_ata_exists: true)
    allow(client).to receive(:latest_blockhash).and_return("11111111111111111111111111111111")
    allow(client).to receive(:account_exists?).and_return(destination_ata_exists)
    allow(client).to receive(:send_transaction).and_return(rpc_signature)
    allow(client).to receive(:signature_status)
      .and_return({ "confirmationStatus" => "confirmed", "err" => nil })
  end

  it "送金に成功したら署名を返す" do
    stub_rpc
    captured = nil
    allow(client).to receive(:send_transaction) { |bytes| captured = bytes; rpc_signature }

    result = call
    expect(result.success?).to be(true)
    expect(result.tx_id).to eq(Payments::Base58.encode(captured[1, 64]))
    expect(result.tx_id).not_to eq(rpc_signature)
    expect(result.message).to include("1 USDC")
  end

  it "署名済みトランザクションは送金元の公開鍵で検証できる" do
    stub_rpc
    captured = nil
    allow(client).to receive(:send_transaction) { |bytes| captured = bytes; rpc_signature }

    call
    expect(captured.getbyte(0)).to eq(1) # 署名数
    signature = captured[1, 64]
    message = captured[65..]
    signer = Payments::SolanaSigner.new(private_key)
    public_key = OpenSSL::PKey.new_raw_public_key("ED25519", signer.public_key)
    expect(public_key.verify(nil, signature, message)).to be(true)
    # transferChecked の命令データ（12 + 金額u64 + 小数桁）が含まれる
    expect(message).to include([ 12 ].pack("C") + [ 1_000_000 ].pack("Q<") + [ 6 ].pack("C"))
  end

  it "宛先のトークンアカウントが無い場合は作成命令も含める" do
    stub_rpc(destination_ata_exists: false)
    captured = nil
    allow(client).to receive(:send_transaction) { |bytes| captured = bytes; rpc_signature }

    call
    ata_program = Payments::SolanaAddress.decode(
      Payments::SolanaAddress::ASSOCIATED_TOKEN_PROGRAM_ID
    )
    expect(captured).to include(ata_program)
  end

  it "着金確認が取れなくても送信成功として返す" do
    stub_rpc
    allow(client).to receive(:signature_status).and_return(nil)

    result = call
    expect(result.success?).to be(true)
    expect(result.message).to include("着金確認待ち")
  end

  it "トランザクションが失敗していたら失敗を返す" do
    stub_rpc
    allow(client).to receive(:signature_status)
      .and_return({ "confirmationStatus" => "confirmed", "err" => { "InstructionError" => [ 0, "Custom" ] } })

    result = call
    expect(result.success?).to be(false)
    expect(result.tx_id).to be_present
    expect(Payments::Base58.decode(result.tx_id).bytesize).to eq(64)
    expect(result.message).to include("送金が失敗しました")
  end

  it "送信自体が失敗したら取引ID付きで再送前の確認を促す" do
    stub_rpc
    allow(client).to receive(:send_transaction)
      .and_raise(Payments::SolanaDevnetClient::Error, "応答を読み取れませんでした")

    result = call
    expect(result.success?).to be(false)
    expect(Payments::Base58.decode(result.tx_id).bytesize).to eq(64)
    expect(result.message).to include("応答を読み取れませんでした")
    expect(result.message).to include("再送前に取引IDで着金を確認")
  end

  it "着金確認が失敗したら送信済み（確認不可）として署名を返す" do
    stub_rpc
    allow(client).to receive(:signature_status)
      .and_raise(Payments::SolanaDevnetClient::Error, "応答を読み取れませんでした")

    result = call
    expect(result.success?).to be(true)
    expect(Payments::Base58.decode(result.tx_id).bytesize).to eq(64)
    expect(result.message).to include("着金確認ができませんでした")
  end

  it "アドレス未登録なら送金せず失敗を返す" do
    result = call(address: nil)
    expect(result.success?).to be(false)
    expect(result.message).to include("登録されていません")
  end

  it "アドレス形式が不正なら送金せず失敗を返す" do
    result = call(address: "0x1234")
    expect(result.success?).to be(false)
    expect(result.message).to include("形式が不正")
  end

  it "秘密鍵が未設定なら送金せず失敗を返す" do
    result = call(private_key: nil)
    expect(result.success?).to be(false)
    expect(result.message).to include("SOLANA_DEVNET_PRIVATE_KEY")
  end

  it "秘密鍵の形式が不正なら失敗を返す" do
    result = call(private_key: "not-a-key")
    expect(result.success?).to be(false)
    expect(result.message).to include("形式が不正")
  end

  it "通信エラーは失敗として返す" do
    allow(client).to receive(:account_exists?)
      .and_raise(Payments::SolanaDevnetClient::Error, "接続できませんでした")
    result = call
    expect(result.success?).to be(false)
    expect(result.message).to eq("接続できませんでした")
  end
end
