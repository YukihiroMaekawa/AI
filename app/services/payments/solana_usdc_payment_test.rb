# frozen_string_literal: true

# USDC 支払いテスト（ミニマム版）。
# Solana devnet へ少額（1 USDC）を実際に送金し、
# 成功／失敗とトランザクション署名を返す。
# 支払い予定・台帳は作らない。送金元は全仕入先共通の擬似アドレスで、
# 秘密鍵は環境変数 SOLANA_DEVNET_PRIVATE_KEY から読む
# （コードやリポジトリには書かない。未設定なら送金せず失敗を返す）。
# 宛先はアドレス文字列だけを受け取り、仕入先オブジェクトには依存しない。
# 命令構築と直列化は Payments::SolanaTransactionBuilder（純粋ロジック）に委譲し、
# ここはブロックハッシュ取得・ATA 有無の確認・署名・送信・着金確認だけを担う。
#
# トランザクション署名は署名バイト列からローカルで確定させ、
# 送信後の失敗でも取引IDを返して再送前の確認を促す
# （送金済みか分からない失敗を「ただの失敗」として返すと二重送金の誘因になる）。
class Payments::SolanaUsdcPaymentTest
  # devnet のテスト用 USDC（Circle 発行）ミント。価値はない
  USDC_MINT_ADDRESS = "4zMMC9srt5Ri5X14GAgXhaHii3GnPAEERYPJgZJDncDU"
  AMOUNT_USDC = Payments::PaymentTest::AMOUNT
  DECIMALS = 6
  AMOUNT_UNITS = AMOUNT_USDC * (10**DECIMALS)
  CONFIRMATION_ATTEMPTS = 15
  CONFIRMATION_INTERVAL_SECONDS = 1

  def self.call(address:, client: Payments::SolanaDevnetClient.new,
                private_key: ENV["SOLANA_DEVNET_PRIVATE_KEY"],
                sleeper: ->(seconds) { sleep(seconds) })
    new(address: address, client: client, private_key: private_key, sleeper: sleeper).call
  end

  def initialize(address:, client:, private_key:, sleeper:)
    @address = address
    @client = client
    @private_key = private_key
    @sleeper = sleeper
  end

  def call
    return failure("支払いアドレスが登録されていません") if @address.blank?
    return failure("支払いアドレスの形式が不正です") unless Payments::SolanaAddress.valid?(@address)
    return failure("SOLANA_DEVNET_PRIVATE_KEY が設定されていません") if @private_key.blank?

    signer = Payments::SolanaSigner.new(@private_key)
    transaction_bytes, signature = build_signed_transaction(signer)
    send_and_confirm(transaction_bytes, signature)
  rescue Payments::SolanaSigner::InvalidPrivateKey
    failure("SOLANA_DEVNET_PRIVATE_KEY の形式が不正です")
  rescue Payments::SolanaDevnetClient::Error => e
    # ここに来るのは送信前の失敗（ATA確認・ブロックハッシュ取得）
    failure(e.message)
  end

  private

  # 署名済みトランザクションと、その取引ID（署名のBase58）を返す
  def build_signed_transaction(signer)
    builder = Payments::SolanaTransactionBuilder.new(
      sender_address: signer.address,
      destination_address: @address,
      mint_address: USDC_MINT_ADDRESS,
      amount_units: AMOUNT_UNITS,
      decimals: DECIMALS,
      create_destination_ata: !@client.account_exists?(destination_ata)
    )
    message = builder.message(blockhash: @client.latest_blockhash)
    signature_bytes = signer.sign(message)
    transaction_bytes = Payments::SolanaTransactionBuilder.assemble(
      signature: signature_bytes, message: message
    )
    [ transaction_bytes, Payments::Base58.encode(signature_bytes) ]
  end

  def destination_ata
    Payments::SolanaAddress.associated_token_address(owner: @address.strip, mint: USDC_MINT_ADDRESS)
  end

  # 送信自体が失敗しても、RPC へ届いて受理された可能性は否定できない。
  # 取引ID付きの失敗として返し、再送前の着金確認を促す
  def send_and_confirm(transaction_bytes, signature)
    @client.send_transaction(transaction_bytes)
    confirm(signature)
  rescue Payments::SolanaDevnetClient::Error => e
    Payments::PaymentTest::Result.new(
      success: false, tx_id: signature,
      message: "#{e.message}（送信済みの可能性もあります。再送前に取引IDで着金を確認してください）"
    )
  end

  # 着金確認自体の失敗は送金の失敗ではないため、
  # 送信済み（確認不可）として署名を返す
  def confirm(signature)
    CONFIRMATION_ATTEMPTS.times do
      status = @client.signature_status(signature)
      if status && status["err"]
        return Payments::PaymentTest::Result.new(
          success: false, tx_id: signature, message: "送金が失敗しました（#{status['err'].inspect}）"
        )
      end
      return success(signature, "devnetへ #{AMOUNT_USDC} USDC を送金しました") if confirmed?(status)

      @sleeper.call(CONFIRMATION_INTERVAL_SECONDS)
    end
    success(signature, "devnetへ #{AMOUNT_USDC} USDC を送信しました（着金確認待ち）")
  rescue Payments::SolanaDevnetClient::Error
    success(signature,
            "devnetへ #{AMOUNT_USDC} USDC を送信しました" \
            "（着金確認ができませんでした。取引IDで確認してください）")
  end

  def confirmed?(status)
    status && %w[confirmed finalized].include?(status["confirmationStatus"])
  end

  def success(signature, message)
    Payments::PaymentTest::Result.new(success: true, tx_id: signature, message: message)
  end

  def failure(message)
    Payments::PaymentTest::Result.new(success: false, tx_id: nil, message: message)
  end
end
