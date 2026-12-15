# frozen_string_literal: true

# Ethereum 支払いテスト（ミニマム版）。
# Sepolia テストネットへ少額（1 USDT / 1 USDC）を実際に送金し、
# 成功／失敗とトランザクションハッシュを返す。
# 支払い予定・台帳は作らない。宛先アドレス文字列だけを受け取り、
# 仕入先オブジェクトには依存しない。
# 送金元は全仕入先共通の擬似アドレスで、秘密鍵は環境変数
# ETHEREUM_SEPOLIA_PRIVATE_KEY から読む
# （コードやリポジトリには書かない。未設定なら送金せず失敗を返す）。
#
# RPC が返したガス価格は無上限に署名しない。手数料総額
# （gas_price × GAS_LIMIT）にキャップを掛け、超えたら署名前に中止する
# （侵害された RPC や価格急騰で手数料を際限なく払わないため）。
# トランザクションハッシュは署名済みトランザクションからローカルで
# 算出し、送信後の失敗でも取引IDを返して再送前の確認を促す
# （送金済みか分からない失敗を「ただの失敗」として返すと二重送金の誘因になる）。
class Payments::EthereumPaymentTest
  CHAIN_ID = 11_155_111 # Sepolia
  AMOUNT = Payments::PaymentTest::AMOUNT
  AMOUNT_UNITS = AMOUNT * 1_000_000 # USDT / USDC とも小数6桁
  GAS_LIMIT = 100_000 # ERC-20 transfer の上限（実際は使った分だけ）
  # 手数料総額の上限 0.01 ETH。ガス価格に直すと 100 gwei まで
  # （Sepolia の通常価格は数 gwei 程度で、十分な余裕がある）
  MAX_TOTAL_FEE_WEI = 10_000_000_000_000_000
  RECEIPT_POLL_ATTEMPTS = 5
  RECEIPT_POLL_INTERVAL_SECONDS = 3

  # Sepolia のテスト用トークンコントラクト。メインネットとは別物で価値はない。
  # USDT は Aave テストネット用、USDC は Circle 公式テストネット用
  TOKENS = {
    "USDT" => "0xaA8E23Fb1079EA71e0a56F48a2aA51851D8433D0",
    "USDC" => "0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238"
  }.freeze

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
    return failure("支払いアドレスが登録されていません") if @address.blank?
    return failure("支払いアドレスの形式が不正です") unless Payments::EthereumAddress.valid?(@address)
    return failure("対応していないトークンです") unless TOKENS.key?(@token)
    return failure("ETHEREUM_SEPOLIA_PRIVATE_KEY が設定されていません") if @private_key.blank?

    signer = Payments::EthereumSigner.new(@private_key)
    verify_chain!
    raw_transaction = build_signed_transaction(signer)
    send_and_confirm(raw_transaction, local_tx_hash(raw_transaction))
  rescue Payments::EthereumSigner::InvalidPrivateKey
    failure("ETHEREUM_SEPOLIA_PRIVATE_KEY の形式が不正です")
  rescue Payments::EthereumSepoliaClient::Error => e
    # ここに来るのは送信前の失敗（チェーン確認・nonce・ガス価格・手数料上限）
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
      gas_price: verified_gas_price,
      gas_limit: GAS_LIMIT,
      to: [ TOKENS.fetch(@token)[2..] ].pack("H*"),
      value: 0,
      data: transfer_data,
      chain_id: CHAIN_ID
    )
  end

  # RPC のガス価格を検証してから署名対象にする。
  # 0 以下は異常応答、手数料総額が上限を超える価格は署名前に中止する
  def verified_gas_price
    gas_price = @client.gas_price
    unless gas_price.is_a?(Integer) && gas_price.positive?
      raise Payments::EthereumSepoliaClient::Error, "ガス価格を取得できませんでした"
    end
    return gas_price if gas_price * GAS_LIMIT <= MAX_TOTAL_FEE_WEI

    raise Payments::EthereumSepoliaClient::Error,
          "ガス価格が高すぎるため送金を中止しました（手数料上限を超えています）。" \
          "時間をおいて再度お試しください"
  end

  # トランザクションハッシュは署名済み生トランザクションの Keccak-256。
  # RPC の返値に頼らずローカルで確定させる
  def local_tx_hash(raw_transaction)
    "0x#{Payments::Keccak256.digest([ raw_transaction[2..] ].pack('H*')).unpack1('H*')}"
  end

  # 送信自体が失敗しても、RPC へ届いて受理された可能性は否定できない。
  # 取引ID付きの失敗として返し、再送前の着金確認を促す
  def send_and_confirm(raw_transaction, tx_hash)
    @client.send_raw_transaction(raw_transaction)
    confirm(tx_hash)
  rescue Payments::EthereumSepoliaClient::Error => e
    Payments::PaymentTest::Result.new(
      success: false, tx_id: tx_hash,
      message: "#{e.message}（送信済みの可能性もあります。再送前に取引IDで着金を確認してください）"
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
  # 確認が間に合わなければ送信済みとしてハッシュを返す。
  # レシート取得自体の失敗は送金の失敗ではないため、
  # 送信済み（確認不可）としてハッシュを返す
  def confirm(tx_hash)
    RECEIPT_POLL_ATTEMPTS.times do |attempt|
      receipt = @client.transaction_receipt(tx_hash)
      return receipt_result(tx_hash, receipt) if receipt

      sleep(@receipt_poll_interval) if attempt < RECEIPT_POLL_ATTEMPTS - 1
    end
    Payments::PaymentTest::Result.new(success: true, tx_id: tx_hash,
               message: "Sepoliaテストネットへ #{AMOUNT} #{@token} を送信しました（着金確認中）")
  rescue Payments::EthereumSepoliaClient::Error
    Payments::PaymentTest::Result.new(
      success: true, tx_id: tx_hash,
      message: "Sepoliaテストネットへ #{AMOUNT} #{@token} を送信しました" \
               "（着金確認ができませんでした。取引IDで確認してください）"
    )
  end

  def receipt_result(tx_hash, receipt)
    if receipt["status"] == "0x1"
      Payments::PaymentTest::Result.new(success: true, tx_id: tx_hash,
                 message: "Sepoliaテストネットへ #{AMOUNT} #{@token} を送金しました")
    else
      Payments::PaymentTest::Result.new(success: false, tx_id: tx_hash,
                 message: "送金トランザクションが失敗しました（残高不足などの可能性があります）")
    end
  end

  def failure(message)
    Payments::PaymentTest::Result.new(success: false, tx_id: nil, message: message)
  end
end
