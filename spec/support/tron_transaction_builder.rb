# frozen_string_literal: true

require "digest"

# テスト用に TRON トランザクション（raw_data_hex の protobuf）を組み立てる。
# ノードが triggersmartcontract で返す形を再現する。
module TronTransactionBuilder
  module_function

  def build(owner_address:, contract_address:, data_hex:, fee_limit:,
            call_value: 0, type: 31,
            expiration: ((Time.current.to_f + 60) * 1000).to_i)
    trigger = field_bytes(1, Payments::TronAddress.decode(owner_address)) +
              field_bytes(2, Payments::TronAddress.decode(contract_address)) +
              field_varint(3, call_value) +
              field_bytes(4, [ data_hex ].pack("H*"))
    parameter = field_bytes(1, "type.googleapis.com/protocol.TriggerSmartContract") +
                field_bytes(2, trigger)
    contract = field_varint(1, type) + field_bytes(2, parameter)
    raw = field_bytes(1, "\x01\x02".b) +
          field_varint(8, expiration) +
          field_bytes(11, contract) +
          field_varint(18, fee_limit)
    { "txID" => Digest::SHA256.hexdigest(raw),
      "raw_data" => {},
      "raw_data_hex" => raw.unpack1("H*") }
  end

  def varint(value)
    bytes = []
    loop do
      byte = value & 0x7f
      value >>= 7
      bytes << (value.zero? ? byte : byte | 0x80)
      break if value.zero?
    end
    bytes.pack("C*")
  end

  def field_varint(number, value)
    varint((number << 3) | 0) + varint(value)
  end

  def field_bytes(number, bytes)
    varint((number << 3) | 2) + varint(bytes.bytesize) + bytes.b
  end
end
