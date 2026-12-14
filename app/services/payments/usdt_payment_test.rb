# frozen_string_literal: true

# 仕入先への USDT 支払いテスト（ミニマム版）。
# TRON テストネット（Nile）へ少額（1 USDT）を実際に送金し、
# 成功／失敗とトランザクションハッシュを返す。
# 支払い予定・台帳は作らない。送金元は全仕入先共通の擬似アドレスで、
# 秘密鍵は環境変数 TRON_TESTNET_PRIVATE_KEY から読む
# （コードやリポジトリには書かない。未設定なら送金せず失敗を返す）。
class Payments::UsdtPaymentTest
  # Nile テストネットのテスト用 USDT（TRC-20）コントラクト。
  # メインネットの USDT とは別物で、価値はない
  USDT_CONTRACT_ADDRESS = "TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf"
  AMOUNT_USDT = 1
  AMOUNT_UNITS = AMOUNT_USDT * 1_000_000 # USDT は小数6桁
  FEE_LIMIT_SUN = 100_000_000 # 100 TRX（手数料上限。実際は使った分だけ）
  TRANSFER_SELECTOR = "a9059cbb" # transfer(address,uint256) のセレクタ

  Result = Struct.new(:success, :tx_hash, :message, keyword_init: true) do
    def success?
      success
    end
  end

  def self.call(supplier:, client: Payments::TronTestnetClient.new,
                private_key: ENV["TRON_TESTNET_PRIVATE_KEY"])
    new(supplier: supplier, client: client, private_key: private_key).call
  end

  def initialize(supplier:, client:, private_key:)
    @supplier = supplier
    @client = client
    @private_key = private_key
  end

  def call
    return failure("仕入先にUSDT支払いアドレスが登録されていません") if @supplier.usdt_payment_address.blank?
    unless Payments::TronAddress.valid?(@supplier.usdt_payment_address)
      return failure("USDT支払いアドレスの形式が不正です")
    end
    return failure("TRON_TESTNET_PRIVATE_KEY が設定されていません") if @private_key.blank?

    signer = Payments::TronSigner.new(@private_key)
    transaction = build_transaction(signer)
    broadcast(signer, transaction)
  rescue Payments::TronSigner::InvalidPrivateKey
    failure("TRON_TESTNET_PRIVATE_KEY の形式が不正です")
  rescue Payments::TronTransactionVerifier::Error => e
    failure(e.message)
  rescue Payments::TronTestnetClient::Error => e
    failure(e.message)
  end

  private

  def build_transaction(signer)
    response = @client.trigger_transfer(
      owner_address: signer.address,
      contract_address: USDT_CONTRACT_ADDRESS,
      parameter: transfer_parameter,
      fee_limit: FEE_LIMIT_SUN
    )
    transaction = response["transaction"]
    if transaction && response.dig("result", "result")
      verify_transaction(signer, transaction)
      return transaction
    end

    raise Payments::TronTestnetClient::Error, node_error_message(response, "トランザクションを作成できませんでした")
  end

  # 署名前に、ノードが返したトランザクションの中身が想定どおりか検証する
  # （侵害されたノードが別送金のトランザクションを返しても署名しない）
  def verify_transaction(signer, transaction)
    Payments::TronTransactionVerifier.call(
      transaction: transaction,
      owner_address: signer.address,
      contract_address: USDT_CONTRACT_ADDRESS,
      data_hex: TRANSFER_SELECTOR + transfer_parameter,
      fee_limit: FEE_LIMIT_SUN
    )
  end

  def broadcast(signer, transaction)
    signed = transaction.merge("signature" => [ signer.sign(transaction["txID"]) ])
    response = @client.broadcast(signed)
    if response["result"]
      Result.new(success: true, tx_hash: response["txid"] || transaction["txID"],
                 message: "テストネットへ #{AMOUNT_USDT} USDT を送金しました")
    else
      failure(node_error_message(response, "送金が拒否されました"))
    end
  end

  # transfer(address,uint256) の ABI パラメータ
  # （宛先20バイトを32バイトへ右寄せ＋金額32バイト）
  def transfer_parameter
    payload = Payments::TronAddress.decode(@supplier.usdt_payment_address)
    address_hex = payload[1..].unpack1("H*")
    ("0" * 24) + address_hex + format("%064x", AMOUNT_UNITS)
  end

  # ノードのエラー応答から表示用メッセージを取り出す
  # （message は16進エンコードされていることがある）
  def node_error_message(response, fallback)
    raw = response["message"].presence || response.dig("result", "message").presence
    return fallback unless raw

    decoded = decode_hex_message(raw)
    "#{fallback}（#{decoded}）"
  end

  def decode_hex_message(raw)
    return raw unless raw.match?(/\A[0-9a-fA-F]+\z/) && raw.length.even?

    [ raw ].pack("H*").force_encoding("UTF-8")
  rescue ArgumentError
    raw
  end

  def failure(message)
    Result.new(success: false, tx_hash: nil, message: message)
  end
end
