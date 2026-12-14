# frozen_string_literal: true

require "digest"

# ノードが返した TRON トランザクションを、署名前に検証する。
#
# 署名対象は txID（raw_data_hex の SHA-256）なので、表示用の
# raw_data JSON ではなく raw_data_hex（protobuf）を実際に解析し、
# 送金元・コントラクト・宛先と金額（transfer の data）・fee_limit が
# 想定どおりであることを確認する。接続先ノードが侵害されて
# 別送金のトランザクションを返しても、署名せずに止めるためのもの。
class Payments::TronTransactionVerifier
  class Error < StandardError; end

  TRIGGER_SMART_CONTRACT = 31
  # 有効期限が遠すぎるトランザクションは、署名だけ取って後から
  # 送信される恐れがあるため受け付けない（通常は60秒程度）
  MAX_EXPIRATION_AHEAD_MS = 10 * 60 * 1000

  def self.call(transaction:, owner_address:, contract_address:, data_hex:, fee_limit:)
    new(transaction: transaction, owner_address: owner_address,
        contract_address: contract_address, data_hex: data_hex,
        fee_limit: fee_limit).call
  end

  def initialize(transaction:, owner_address:, contract_address:, data_hex:, fee_limit:)
    @transaction = transaction
    @owner_address = owner_address
    @contract_address = contract_address
    @data_hex = data_hex.downcase
    @fee_limit = fee_limit
  end

  def call
    raw = verified_raw_bytes
    fields = parse_fields(raw)
    verify_fee_limit(fields)
    verify_expiration(fields)
    verify_contract(fields)
    true
  end

  private

  # txID が raw_data_hex の SHA-256 と一致することまで確認して
  # raw_data のバイト列を返す（一致しなければ署名対象が別物）
  def verified_raw_bytes
    tx_id = @transaction["txID"].to_s.downcase
    raw_hex = @transaction["raw_data_hex"].to_s.downcase
    raise Error, mismatch_message unless tx_id.match?(/\A[0-9a-f]{64}\z/)
    raise Error, mismatch_message unless raw_hex.match?(/\A[0-9a-f]+\z/) && raw_hex.length.even?

    raw = [ raw_hex ].pack("H*")
    raise Error, mismatch_message unless Digest::SHA256.hexdigest(raw) == tx_id

    raw
  end

  def verify_fee_limit(fields)
    fee_limit = varint_field(fields, 18)
    raise Error, mismatch_message if fee_limit.nil? || fee_limit <= 0 || fee_limit > @fee_limit
  end

  def verify_expiration(fields)
    expiration = varint_field(fields, 8)
    now_ms = (Time.current.to_f * 1000).to_i
    raise Error, mismatch_message if expiration.nil? || expiration <= now_ms
    raise Error, mismatch_message if expiration > now_ms + MAX_EXPIRATION_AHEAD_MS
  end

  def verify_contract(fields)
    contracts = fields.select { |number, _wire, _value| number == 11 }
    raise Error, mismatch_message unless contracts.size == 1

    contract = parse_fields(bytes_value(contracts.first))
    raise Error, mismatch_message unless varint_field(contract, 1) == TRIGGER_SMART_CONTRACT
    raise Error, mismatch_message unless (varint_field(contract, 5) || 0).zero?

    parameter = parse_fields(bytes_field(contract, 2))
    type_url = bytes_field(parameter, 1).to_s
    raise Error, mismatch_message unless type_url.end_with?("TriggerSmartContract")

    verify_trigger(parse_fields(bytes_field(parameter, 2)))
  end

  def verify_trigger(trigger)
    raise Error, mismatch_message unless bytes_field(trigger, 1) == address_payload(@owner_address)
    raise Error, mismatch_message unless bytes_field(trigger, 2) == address_payload(@contract_address)
    raise Error, mismatch_message unless (varint_field(trigger, 3) || 0).zero?
    raise Error, mismatch_message unless (varint_field(trigger, 5) || 0).zero?
    raise Error, mismatch_message unless (varint_field(trigger, 6) || 0).zero?

    data = bytes_field(trigger, 4)
    raise Error, mismatch_message unless data && data.unpack1("H*") == @data_hex
  end

  def address_payload(address)
    Payments::TronAddress.decode(address) || raise(Error, mismatch_message)
  end

  def mismatch_message
    "ノードが返したトランザクションの内容が想定と一致しないため、署名せず中止しました"
  end

  # --- protobuf の最小パーサ（varint と length-delimited のみ） ---

  # [field_number, wire_type, value] の配列。value は Integer か String
  def parse_fields(bytes)
    raise Error, mismatch_message if bytes.nil?

    fields = []
    offset = 0
    while offset < bytes.bytesize
      tag, offset = read_varint(bytes, offset)
      number = tag >> 3
      wire = tag & 0x07
      raise Error, mismatch_message if number.zero?

      value, offset = read_value(bytes, offset, wire)
      fields << [ number, wire, value ]
    end
    fields
  end

  def read_value(bytes, offset, wire)
    case wire
    when 0 then read_varint(bytes, offset)
    when 2
      length, offset = read_varint(bytes, offset)
      raise Error, mismatch_message if offset + length > bytes.bytesize

      [ bytes[offset, length], offset + length ]
    else
      raise Error, mismatch_message
    end
  end

  def read_varint(bytes, offset)
    result = 0
    shift = 0
    loop do
      raise Error, mismatch_message if offset >= bytes.bytesize || shift >= 64

      byte = bytes.getbyte(offset)
      offset += 1
      result |= (byte & 0x7f) << shift
      return [ result, offset ] if (byte & 0x80).zero?

      shift += 7
    end
  end

  # 同じフィールドが複数あれば不正として扱う
  def single_field(fields, number, wire)
    matched = fields.select { |n, w, _v| n == number }
    raise Error, mismatch_message if matched.size > 1
    return nil if matched.empty?
    raise Error, mismatch_message unless matched.first[1] == wire

    matched.first[2]
  end

  def varint_field(fields, number)
    single_field(fields, number, 0)
  end

  def bytes_field(fields, number)
    single_field(fields, number, 2)
  end

  def bytes_value(field)
    raise Error, mismatch_message unless field[1] == 2

    field[2]
  end
end
