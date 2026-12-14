# frozen_string_literal: true

# Solana の SPL Token 送金トランザクションの命令構築と直列化（純粋ロジック）。
# ネットワーク・秘密鍵・DB には触れず、入力から署名対象の
# メッセージバイト列が決まる。送金の実行（ブロックハッシュ取得・
# ATA 有無の確認・署名・送信・着金確認）は SolanaUsdcPaymentTest が担う。
class Payments::SolanaTransactionBuilder
  SYSTEM_PROGRAM_ID = "11111111111111111111111111111111"

  AccountMeta = Struct.new(:address, :signer, :writable)
  Instruction = Struct.new(:program_id, :accounts, :data)

  # 宛先 ATA が無い場合の作成命令（冪等版）を先頭に付けるかは
  # create_destination_ata で呼び出し側が決める
  def initialize(sender_address:, destination_address:, mint_address:,
                 amount_units:, decimals:, create_destination_ata:)
    @sender_address = sender_address
    @destination_address = destination_address.strip
    @mint_address = mint_address
    @amount_units = amount_units
    @decimals = decimals
    @create_destination_ata = create_destination_ata
  end

  # 署名対象のレガシーメッセージ（ヘッダー＋アカウントキー＋
  # ブロックハッシュ＋命令）を直列化して返す
  def message(blockhash:)
    instructions = build_instructions
    account_keys, readonly_unsigned = compile_account_keys(instructions)
    header = [ 1, 0, readonly_unsigned ].pack("C3")
    keys = self.class.compact_length(account_keys.size) +
           account_keys.map { |address| Payments::SolanaAddress.decode(address) }.join
    header + keys + Payments::SolanaAddress.decode(blockhash) +
      serialize_instructions(instructions, account_keys)
  end

  # 署名済みトランザクション（署名数＋署名＋メッセージ）へ組み立てる
  def self.assemble(signature:, message:)
    compact_length(1) + signature + message
  end

  # compact-u16（7ビットずつの可変長）
  def self.compact_length(length)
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

  private

  def build_instructions
    source_ata = associated_token_address(@sender_address)
    destination_ata = associated_token_address(@destination_address)
    list = []
    list << create_ata_instruction(destination_ata) if @create_destination_ata
    list << transfer_instruction(source_ata, destination_ata)
    list
  end

  def associated_token_address(owner)
    Payments::SolanaAddress.associated_token_address(owner: owner, mint: @mint_address)
  end

  # 宛先の Associated Token Account 作成（冪等版）
  def create_ata_instruction(destination_ata)
    Instruction.new(
      Payments::SolanaAddress::ASSOCIATED_TOKEN_PROGRAM_ID,
      [
        AccountMeta.new(@sender_address, true, true),
        AccountMeta.new(destination_ata, false, true),
        AccountMeta.new(@destination_address, false, false),
        AccountMeta.new(@mint_address, false, false),
        AccountMeta.new(SYSTEM_PROGRAM_ID, false, false),
        AccountMeta.new(Payments::SolanaAddress::TOKEN_PROGRAM_ID, false, false)
      ],
      [ 1 ].pack("C") # CreateIdempotent
    )
  end

  # SPL Token transferChecked
  def transfer_instruction(source_ata, destination_ata)
    Instruction.new(
      Payments::SolanaAddress::TOKEN_PROGRAM_ID,
      [
        AccountMeta.new(source_ata, false, true),
        AccountMeta.new(@mint_address, false, false),
        AccountMeta.new(destination_ata, false, true),
        AccountMeta.new(@sender_address, true, false)
      ],
      [ 12 ].pack("C") + [ @amount_units ].pack("Q<") + [ @decimals ].pack("C")
    )
  end

  # 署名者（手数料支払い）を先頭に、書き込み可→読み取り専用の順で並べる
  def compile_account_keys(instructions)
    metas = {}
    instructions.each do |instruction|
      instruction.accounts.each { |meta| merge_meta(metas, meta) }
      merge_meta(metas, AccountMeta.new(instruction.program_id, false, false))
    end
    writable = metas.values.reject(&:signer).select(&:writable).map(&:address)
    readonly = metas.values.reject(&:signer).reject(&:writable).map(&:address)
    [ [ @sender_address ] + writable + readonly, readonly.size ]
  end

  def merge_meta(metas, meta)
    existing = metas[meta.address]
    return metas[meta.address] = meta unless existing

    existing.signer ||= meta.signer
    existing.writable ||= meta.writable
  end

  def serialize_instructions(instructions, account_keys)
    self.class.compact_length(instructions.size) + instructions.map do |instruction|
      indices = instruction.accounts.map { |meta| account_keys.index(meta.address) }
      [ account_keys.index(instruction.program_id) ].pack("C") +
        self.class.compact_length(indices.size) + indices.pack("C*") +
        self.class.compact_length(instruction.data.bytesize) + instruction.data
    end.join
  end
end
