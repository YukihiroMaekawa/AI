# frozen_string_literal: true

# 仕入先への USDT 支払いテスト（ミニマム版）。
# TRON テストネット（Nile）へ少額（1 USDT）を実際に送金し、
# 成功／失敗とトランザクションハッシュを返す。
# 支払い予定・台帳は作らない。送金元は全仕入先共通の擬似アドレスで、
# 秘密鍵は環境変数 TRON_TESTNET_PRIVATE_KEY から読む
# （コードやリポジトリには書かない。未設定なら送金せず失敗を返す）。
#
# ノード応答の形状が想定と違う場合は例外を漏らさず失敗として返す。
# broadcast 後の失敗は、署名前に検証済みの txID を取引IDとして返し、
# 再送前の着金確認を促す（送金済みか分からない失敗を「ただの失敗」
# として返すと二重送金の誘因になる）。
class Payments::TronUsdtPaymentTest
  # Nile テストネットのテスト用 USDT（TRC-20）コントラクト。
  # メインネットの USDT とは別物で、価値はない
  USDT_CONTRACT_ADDRESS = "TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf"
  AMOUNT_USDT = Payments::PaymentTest::AMOUNT
  AMOUNT_UNITS = AMOUNT_USDT * 1_000_000 # USDT は小数6桁
  FEE_LIMIT_SUN = 100_000_000 # 100 TRX（手数料上限。実際は使った分だけ）
  TRANSFER_SELECTOR = "a9059cbb" # transfer(address,uint256) のセレクタ

  def self.call(address:, client: Payments::TronTestnetClient.new,
                private_key: ENV["TRON_TESTNET_PRIVATE_KEY"])
    new(address: address, client: client, private_key: private_key).call
  end

  def initialize(address:, client:, private_key:)
    @address = address.to_s.strip
    @client = client
    @private_key = private_key
  end

  def call
    return failure("支払いアドレスが登録されていません") if @address.blank?
    unless Payments::TronAddress.valid?(@address)
      return failure("支払いアドレスの形式が不正です")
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
    # ここに来るのは送信前の失敗（トランザクション作成）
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
    transaction = response.is_a?(Hash) ? response["transaction"] : nil
    if transaction.is_a?(Hash) && trigger_succeeded?(response)
      verify_transaction(signer, transaction)
      return transaction
    end

    raise Payments::TronTestnetClient::Error, node_error_message(response, "トランザクションを作成できませんでした")
  end

  def trigger_succeeded?(response)
    result = response["result"]
    result.is_a?(Hash) && result["result"] == true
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

  # broadcast 自体が失敗しても、ノードへ届いて受理された可能性は
  # 否定できない。検証済み txID を取引IDとして返し、再送前の確認を促す。
  # 取引IDはノードの返値ではなく、署名前に検証した txID を正とする
  def broadcast(signer, transaction)
    signed = transaction.merge("signature" => [ signer.sign(transaction["txID"]) ])
    response = @client.broadcast(signed)
    return broadcast_result(response, transaction) if response.is_a?(Hash) && response.key?("result")

    unknown_outcome_failure(transaction, "テストネットAPIの応答を読み取れませんでした")
  rescue Payments::TronTestnetClient::Error => e
    unknown_outcome_failure(transaction, e.message)
  end

  def broadcast_result(response, transaction)
    if response["result"] == true
      Payments::PaymentTest::Result.new(success: true, tx_id: transaction["txID"],
                 message: "テストネットへ #{AMOUNT_USDT} USDT を送金しました")
    else
      Payments::PaymentTest::Result.new(
        success: false, tx_id: transaction["txID"],
        message: node_error_message(response, "送金が拒否されました")
      )
    end
  end

  def unknown_outcome_failure(transaction, message)
    Payments::PaymentTest::Result.new(
      success: false, tx_id: transaction["txID"],
      message: "#{message}（送信済みの可能性もあります。再送前に取引IDで着金を確認してください）"
    )
  end

  # transfer(address,uint256) の ABI パラメータ
  # （宛先20バイトを32バイトへ右寄せ＋金額32バイト）
  def transfer_parameter
    payload = Payments::TronAddress.decode(@address)
    address_hex = payload[1..].unpack1("H*")
    ("0" * 24) + address_hex + format("%064x", AMOUNT_UNITS)
  end

  # ノードのエラー応答から表示用メッセージを取り出す
  # （message は16進エンコードされていることがある）
  def node_error_message(response, fallback)
    return fallback unless response.is_a?(Hash)

    raw = string_message(response["message"]) ||
          string_message(response["result"].is_a?(Hash) ? response["result"]["message"] : nil)
    return fallback unless raw

    "#{fallback}（#{decode_hex_message(raw)}）"
  end

  def string_message(value)
    value if value.is_a?(String) && value.present?
  end

  def decode_hex_message(raw)
    return raw unless raw.match?(/\A[0-9a-fA-F]+\z/) && raw.length.even?

    [ raw ].pack("H*").force_encoding("UTF-8")
  rescue ArgumentError
    raw
  end

  def failure(message)
    Payments::PaymentTest::Result.new(success: false, tx_id: nil, message: message)
  end
end
