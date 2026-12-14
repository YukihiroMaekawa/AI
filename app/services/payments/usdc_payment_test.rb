# frozen_string_literal: true

# USDC 支払いテスト（ミニマム版）。
# Solana devnet へ少額（1 USDC）を実際に送金し、
# 成功／失敗とトランザクション署名を返す。
# 支払い予定・台帳は作らない。送金元は全仕入先共通の擬似アドレスで、
# 秘密鍵は環境変数 SOLANA_DEVNET_PRIVATE_KEY から読む
# （コードやリポジトリには書かない。未設定なら送金せず失敗を返す）。
# 宛先はアドレス文字列だけを受け取り、仕入先オブジェクトには依存しない。
class Payments::UsdcPaymentTest
  # devnet のテスト用 USDC（Circle 発行）ミント。価値はない
  USDC_MINT_ADDRESS = "4zMMC9srt5Ri5X14GAgXhaHii3GnPAEERYPJgZJDncDU"
  AMOUNT_USDC = 1
  DECIMALS = 6
  AMOUNT_UNITS = AMOUNT_USDC * (10**DECIMALS)
  SYSTEM_PROGRAM_ID = "11111111111111111111111111111111"
  CONFIRMATION_ATTEMPTS = 15
  CONFIRMATION_INTERVAL_SECONDS = 1

  Result = Struct.new(:success, :signature, :message, keyword_init: true) do
    def success?
      success
    end
  end

  AccountMeta = Struct.new(:address, :signer, :writable)
  Instruction = Struct.new(:program_id, :accounts, :data)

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
    return failure("Solana支払いアドレスが登録されていません") if @address.blank?
    return failure("Solana支払いアドレスの形式が不正です") unless Payments::SolanaAddress.valid?(@address)
    return failure("SOLANA_DEVNET_PRIVATE_KEY が設定されていません") if @private_key.blank?

    signer = Payments::SolanaSigner.new(@private_key)
    signature = @client.send_transaction(build_signed_transaction(signer))
    confirm(signature)
  rescue Payments::SolanaSigner::InvalidPrivateKey
    failure("SOLANA_DEVNET_PRIVATE_KEY の形式が不正です")
  rescue Payments::SolanaDevnetClient::Error => e
    failure(e.message)
  end

  private

  def build_signed_transaction(signer)
    message = serialize_message(signer, instructions(signer), @client.latest_blockhash)
    signature = signer.sign(message)
    compact_length(1) + signature + message
  end

  def instructions(signer)
    source_ata = associated_token_address(signer.address)
    destination_ata = associated_token_address(@address.strip)
    list = []
    list << create_ata_instruction(signer, destination_ata) unless @client.account_exists?(destination_ata)
    list << transfer_instruction(signer, source_ata, destination_ata)
    list
  end

  def associated_token_address(owner)
    Payments::SolanaAddress.associated_token_address(owner: owner, mint: USDC_MINT_ADDRESS)
  end

  # 宛先の Associated Token Account が無い場合の作成（冪等版）
  def create_ata_instruction(signer, destination_ata)
    Instruction.new(
      Payments::SolanaAddress::ASSOCIATED_TOKEN_PROGRAM_ID,
      [
        AccountMeta.new(signer.address, true, true),
        AccountMeta.new(destination_ata, false, true),
        AccountMeta.new(@address.strip, false, false),
        AccountMeta.new(USDC_MINT_ADDRESS, false, false),
        AccountMeta.new(SYSTEM_PROGRAM_ID, false, false),
        AccountMeta.new(Payments::SolanaAddress::TOKEN_PROGRAM_ID, false, false)
      ],
      [ 1 ].pack("C") # CreateIdempotent
    )
  end

  # SPL Token transferChecked
  def transfer_instruction(signer, source_ata, destination_ata)
    Instruction.new(
      Payments::SolanaAddress::TOKEN_PROGRAM_ID,
      [
        AccountMeta.new(source_ata, false, true),
        AccountMeta.new(USDC_MINT_ADDRESS, false, false),
        AccountMeta.new(destination_ata, false, true),
        AccountMeta.new(signer.address, true, false)
      ],
      [ 12 ].pack("C") + [ AMOUNT_UNITS ].pack("Q<") + [ DECIMALS ].pack("C")
    )
  end

  # レガシーメッセージの直列化（ヘッダー＋アカウントキー＋ブロックハッシュ＋命令）
  def serialize_message(signer, instructions, blockhash)
    account_keys, readonly_unsigned = compile_account_keys(signer, instructions)
    header = [ 1, 0, readonly_unsigned ].pack("C3")
    keys = compact_length(account_keys.size) +
           account_keys.map { |address| Payments::SolanaAddress.decode(address) }.join
    header + keys + Payments::SolanaAddress.decode(blockhash) +
      serialize_instructions(instructions, account_keys)
  end

  # 署名者（手数料支払い）を先頭に、書き込み可→読み取り専用の順で並べる
  def compile_account_keys(signer, instructions)
    metas = {}
    instructions.each do |instruction|
      instruction.accounts.each { |meta| merge_meta(metas, meta) }
      merge_meta(metas, AccountMeta.new(instruction.program_id, false, false))
    end
    writable = metas.values.reject(&:signer).select(&:writable).map(&:address)
    readonly = metas.values.reject(&:signer).reject(&:writable).map(&:address)
    [ [ signer.address ] + writable + readonly, readonly.size ]
  end

  def merge_meta(metas, meta)
    existing = metas[meta.address]
    return metas[meta.address] = meta unless existing

    existing.signer ||= meta.signer
    existing.writable ||= meta.writable
  end

  def serialize_instructions(instructions, account_keys)
    compact_length(instructions.size) + instructions.map do |instruction|
      indices = instruction.accounts.map { |meta| account_keys.index(meta.address) }
      [ account_keys.index(instruction.program_id) ].pack("C") +
        compact_length(indices.size) + indices.pack("C*") +
        compact_length(instruction.data.bytesize) + instruction.data
    end.join
  end

  # compact-u16（7ビットずつの可変長）
  def compact_length(length)
    bytes = []
    remaining = length
    loop do
      byte = remaining & 0x7f
      remaining >>= 7
      byte |= 0x80 if remaining.positive?
      bytes << byte
      break if remaining.zero?
    end
    bytes.pack("C*")
  end

  def confirm(signature)
    CONFIRMATION_ATTEMPTS.times do
      status = @client.signature_status(signature)
      return failure("送金が失敗しました（#{status['err'].inspect}）") if status && status["err"]
      return success(signature, "devnetへ #{AMOUNT_USDC} USDC を送金しました") if confirmed?(status)

      @sleeper.call(CONFIRMATION_INTERVAL_SECONDS)
    end
    success(signature, "devnetへ #{AMOUNT_USDC} USDC を送信しました（着金確認待ち）")
  end

  def confirmed?(status)
    status && %w[confirmed finalized].include?(status["confirmationStatus"])
  end

  def success(signature, message)
    Result.new(success: true, signature: signature, message: message)
  end

  def failure(message)
    Result.new(success: false, signature: nil, message: message)
  end
end
