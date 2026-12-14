# frozen_string_literal: true

require "rails_helper"
require "digest"

RSpec.describe Payments::TronTransactionVerifier do
  let(:owner_address) { "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC" }
  let(:contract_address) { Payments::TronUsdtPaymentTest::USDT_CONTRACT_ADDRESS }
  let(:recipient_address) { contract_address }
  let(:fee_limit) { Payments::TronUsdtPaymentTest::FEE_LIMIT_SUN }
  let(:data_hex) do
    payload = Payments::TronAddress.decode(recipient_address)
    Payments::TronUsdtPaymentTest::TRANSFER_SELECTOR +
      ("0" * 24) + payload[1..].unpack1("H*") + format("%064x", 1_000_000)
  end

  def build_transaction(owner: owner_address, contract: contract_address,
                        data: data_hex, fee: fee_limit, call_value: 0,
                        type: 31, expiration: ((Time.current.to_f + 60) * 1000).to_i)
    TronTransactionBuilder.build(
      owner_address: owner, contract_address: contract, data_hex: data,
      fee_limit: fee, call_value: call_value, type: type, expiration: expiration
    )
  end

  def verify(transaction)
    described_class.call(transaction: transaction, owner_address: owner_address,
                         contract_address: contract_address, data_hex: data_hex,
                         fee_limit: fee_limit)
  end

  it "想定どおりのトランザクションを受け付ける" do
    expect(verify(build_transaction)).to be(true)
  end

  it "宛先が違うトランザクションを拒否する" do
    other = Payments::TronAddress.encode("\x41".b + ("\x11".b * 20))
    payload = Payments::TronAddress.decode(other)
    tampered_data = Payments::TronUsdtPaymentTest::TRANSFER_SELECTOR +
                    ("0" * 24) + payload[1..].unpack1("H*") + format("%064x", 1_000_000)
    expect { verify(build_transaction(data: tampered_data)) }
      .to raise_error(described_class::Error, /一致しない/)
  end

  it "金額が違うトランザクションを拒否する" do
    payload = Payments::TronAddress.decode(recipient_address)
    tampered_data = Payments::TronUsdtPaymentTest::TRANSFER_SELECTOR +
                    ("0" * 24) + payload[1..].unpack1("H*") + format("%064x", 999_000_000)
    expect { verify(build_transaction(data: tampered_data)) }
      .to raise_error(described_class::Error, /一致しない/)
  end

  it "コントラクトが違うトランザクションを拒否する" do
    other = Payments::TronAddress.encode("\x41".b + ("\x22".b * 20))
    expect { verify(build_transaction(contract: other)) }
      .to raise_error(described_class::Error, /一致しない/)
  end

  it "送金元が違うトランザクションを拒否する" do
    other = Payments::TronAddress.encode("\x41".b + ("\x33".b * 20))
    expect { verify(build_transaction(owner: other)) }
      .to raise_error(described_class::Error, /一致しない/)
  end

  it "fee_limit が上限を超えるトランザクションを拒否する" do
    expect { verify(build_transaction(fee: fee_limit + 1)) }
      .to raise_error(described_class::Error, /一致しない/)
  end

  it "call_value 付きのトランザクションを拒否する" do
    expect { verify(build_transaction(call_value: 1_000_000)) }
      .to raise_error(described_class::Error, /一致しない/)
  end

  it "contract type が違うトランザクションを拒否する" do
    expect { verify(build_transaction(type: 1)) }
      .to raise_error(described_class::Error, /一致しない/)
  end

  it "有効期限が遠すぎるトランザクションを拒否する" do
    far = ((Time.current.to_f + 86_400) * 1000).to_i
    expect { verify(build_transaction(expiration: far)) }
      .to raise_error(described_class::Error, /一致しない/)
  end

  it "txID が raw_data_hex と一致しないトランザクションを拒否する" do
    transaction = build_transaction
    transaction["txID"] = "ab" * 32
    expect { verify(transaction) }.to raise_error(described_class::Error, /一致しない/)
  end

  it "壊れた raw_data_hex を拒否する" do
    raw = "\xff\xff".b
    transaction = { "txID" => Digest::SHA256.hexdigest(raw),
                    "raw_data_hex" => raw.unpack1("H*") }
    expect { verify(transaction) }.to raise_error(described_class::Error, /一致しない/)
  end

  it "txID や raw_data_hex の形式が不正なら拒否する" do
    expect { verify({ "txID" => "xyz", "raw_data_hex" => "00" }) }
      .to raise_error(described_class::Error, /一致しない/)
    expect { verify({ "txID" => "ab" * 32, "raw_data_hex" => "zz" }) }
      .to raise_error(described_class::Error, /一致しない/)
    expect { verify({}) }.to raise_error(described_class::Error, /一致しない/)
  end

  it "有効期限切れ・fee_limit なしを拒否する" do
    past = ((Time.current.to_f - 60) * 1000).to_i
    expect { verify(build_transaction(expiration: past)) }
      .to raise_error(described_class::Error, /一致しない/)
    expect { verify(build_transaction(fee: 0)) }
      .to raise_error(described_class::Error, /一致しない/)
  end

  def transaction_from_raw(raw)
    { "txID" => Digest::SHA256.hexdigest(raw), "raw_data_hex" => raw.unpack1("H*") }
  end

  it "contract が無い・複数あるトランザクションを拒否する" do
    expiration = ((Time.current.to_f + 60) * 1000).to_i
    base = TronTransactionBuilder.field_varint(8, expiration) +
           TronTransactionBuilder.field_varint(18, fee_limit)
    expect { verify(transaction_from_raw(base)) }
      .to raise_error(described_class::Error, /一致しない/)

    valid = build_transaction
    raw = [ valid["raw_data_hex"] ].pack("H*") +
          TronTransactionBuilder.field_bytes(11, "".b)
    expect { verify(transaction_from_raw(raw)) }
      .to raise_error(described_class::Error, /一致しない/)
  end

  it "permission_id やトークン送金が付いたトランザクションを拒否する" do
    trigger = TronTransactionBuilder.field_bytes(1, Payments::TronAddress.decode(owner_address)) +
              TronTransactionBuilder.field_bytes(2, Payments::TronAddress.decode(contract_address)) +
              TronTransactionBuilder.field_bytes(4, [ data_hex ].pack("H*")) +
              TronTransactionBuilder.field_varint(5, 100) +
              TronTransactionBuilder.field_varint(6, 7)
    parameter = TronTransactionBuilder.field_bytes(1, "type.googleapis.com/protocol.TriggerSmartContract") +
                TronTransactionBuilder.field_bytes(2, trigger)
    contract = TronTransactionBuilder.field_varint(1, 31) +
               TronTransactionBuilder.field_bytes(2, parameter) +
               TronTransactionBuilder.field_varint(5, 1)
    expiration = ((Time.current.to_f + 60) * 1000).to_i
    raw = TronTransactionBuilder.field_varint(8, expiration) +
          TronTransactionBuilder.field_bytes(11, contract) +
          TronTransactionBuilder.field_varint(18, fee_limit)
    expect { verify(transaction_from_raw(raw)) }
      .to raise_error(described_class::Error, /一致しない/)
  end

  it "type_url が違うトランザクションを拒否する" do
    trigger = TronTransactionBuilder.field_bytes(1, Payments::TronAddress.decode(owner_address)) +
              TronTransactionBuilder.field_bytes(2, Payments::TronAddress.decode(contract_address)) +
              TronTransactionBuilder.field_bytes(4, [ data_hex ].pack("H*"))
    parameter = TronTransactionBuilder.field_bytes(1, "type.googleapis.com/protocol.TransferContract") +
                TronTransactionBuilder.field_bytes(2, trigger)
    contract = TronTransactionBuilder.field_varint(1, 31) +
               TronTransactionBuilder.field_bytes(2, parameter)
    expiration = ((Time.current.to_f + 60) * 1000).to_i
    raw = TronTransactionBuilder.field_varint(8, expiration) +
          TronTransactionBuilder.field_bytes(11, contract) +
          TronTransactionBuilder.field_varint(18, fee_limit)
    expect { verify(transaction_from_raw(raw)) }
      .to raise_error(described_class::Error, /一致しない/)
  end

  it "未知の wire type や長さ超過の protobuf を拒否する" do
    expect { verify(transaction_from_raw("\x0d\x00\x00\x00\x00".b)) }
      .to raise_error(described_class::Error, /一致しない/)
    expect { verify(transaction_from_raw("\x0a\x05\x01".b)) }
      .to raise_error(described_class::Error, /一致しない/)
    expect { verify(transaction_from_raw("\x00".b)) }
      .to raise_error(described_class::Error, /一致しない/)
  end

  it "同じフィールドが重複するトランザクションを拒否する" do
    valid = build_transaction
    raw = [ valid["raw_data_hex"] ].pack("H*") +
          TronTransactionBuilder.field_varint(18, fee_limit)
    expect { verify(transaction_from_raw(raw)) }
      .to raise_error(described_class::Error, /一致しない/)
  end
end
