# frozen_string_literal: true

# Ethereum 支払いテスト（ミニマム版）。
# Sepolia テストネットへ少額（1 USDT / 1 USDC）を実際に送金し、
# 成功／失敗とトランザクションハッシュを返す。
# 支払い予定・台帳は作らない。宛先アドレス文字列だけを受け取り、
# 仕入先オブジェクトには依存しない。
# 送金元は全仕入先共通の擬似アドレスで、秘密鍵は環境変数
# ETHEREUM_SEPOLIA_PRIVATE_KEY から読む
# （コードやリポジトリには書かない。未設定なら送金せず失敗を返す）。
class Payments::EthereumPaymentTest
  CHAIN_ID = 11_155_111 # Sepolia
  AMOUNT = 1
  AMOUNT_UNITS = AMOUNT * 1_000_000 # USDT / USDC とも小数6桁
  GAS_LIMIT = 100_000 # ERC-20 transfer の上限（実際は使った分だけ）
  RECEIPT_POLL_ATTEMPTS = 5
  RECEIPT_POLL_INTERVAL_SECONDS = 3

  # Sepolia のテスト用トークンコントラクト。メインネットとは別物で価値はない。
  # USDT は Aave テストネット用、USDC は Circle 公式テストネット用
  TOKENS = {
    "USDT" => "0xaA8E23Fb1079EA71e0a56F48a2aA51851D8433D0",
    "USDC" => "0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238"
  }.freeze

  Result = Struct.new(:success, :tx_hash, :message, keyword_init: true) do
    def success?
      success
    end
  end

  def self.call(address:, token:, client: Payments::EthereumSepoliaClient.new,
                private_key: ENV["ETHEREUM_SEPOLIA_PRIVATE_KEY"],
                receipt_poll_interval: RECEIPT_POLL_INTERVAL_SECONDS)
    new(address: address, token: token, client: client, private_key: private_key,
        receipt_poll_interval: receipt_poll_interval).call
  end

  def initialize(address:, token:, client:, private_key:, receipt_poll_interval:)
    @address = address
    @token = token.to_s.upcase
    @client = client
    @private_key = private_key
    @receipt_poll_interval = receipt_poll_interval
  end

  def call
    return failure("仕入先にEthereum支払いアドレスが登録されていません") if @address.blank?
    return failure("Ethereum支払いアドレスの形式が不正です") unless Payments::EthereumAddress.valid?(@address)
    return failure("対応していないトークンです") unless TOKENS.key?(@token)
    return failure("ETHEREUM_SEPOLIA_PRIVATE_KEY が設定されていません") if @private_key.blank?

    signer = Payments::EthereumSigner.new(@private_key)
    verify_chain!
    tx_hash = @client.send_raw_transaction(build_signed_transaction(signer))
    confirm(tx_hash)
  rescue Payments::EthereumSigner::InvalidPrivateKey
    failure("ETHEREUM_SEPOLIA_PRIVATE_KEY の形式が不正です")
  rescue Payments::EthereumSepoliaClient::Error => e
    failure(e.message)
  end

  private

  # 接続先が Sepolia でない場合は送金しない（メインネット誤送信の防止）
  def verify_chain!
    return if @client.chain_id == CHAIN_ID

    raise Payments::EthereumSepoliaClient::Error,
          "接続先がSepoliaテストネットではありません。ETHEREUM_SEPOLIA_RPC_URL を確認してください"
  end

  def build_signed_transaction(signer)
    signer.sign_transaction(
      nonce: @client.transaction_count(signer.address),
      gas_price: @client.gas_price,
      gas_limit: GAS_LIMIT,
      to: [ TOKENS.fetch(@token)[2..] ].pack("H*"),
      value: 0,
      data: transfer_data,
      chain_id: CHAIN_ID
    )
  end

  # transfer(address,uint256) の ABI データ
  # （関数セレクタ＋宛先20バイトを32バイトへ右寄せ＋金額32バイト）
  def transfer_data
    selector = Payments::Keccak256.digest("transfer(address,uint256)")[0, 4]
    selector + ("\x00".b * 12) + [ @address[2..] ].pack("H*") +
      [ format("%064x", AMOUNT_UNITS) ].pack("H*")
  end

  # レシートを確認し、失敗（revert）なら失敗として返す。
  # 確認が間に合わなければ送信済みとしてハッシュを返す
  def confirm(tx_hash)
    RECEIPT_POLL_ATTEMPTS.times do |attempt|
      receipt = @client.transaction_receipt(tx_hash)
      return receipt_result(tx_hash, receipt) if receipt

      sleep(@receipt_poll_interval) if attempt < RECEIPT_POLL_ATTEMPTS - 1
    end
    Result.new(success: true, tx_hash: tx_hash,
               message: "Sepoliaテストネットへ #{AMOUNT} #{@token} を送信しました（着金確認中）")
  end

  def receipt_result(tx_hash, receipt)
    if receipt["status"] == "0x1"
      Result.new(success: true, tx_hash: tx_hash,
                 message: "Sepoliaテストネットへ #{AMOUNT} #{@token} を送金しました")
    else
      Result.new(success: false, tx_hash: tx_hash,
                 message: "送金トランザクションが失敗しました（残高不足などの可能性があります）")
    end
  end

  def failure(message)
    Result.new(success: false, tx_hash: nil, message: message)
  end
end
