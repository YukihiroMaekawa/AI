# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::SolanaDevnetClient do
  def stub_http(code:, body:)
    response = instance_double(Net::HTTPResponse, code: code.to_s, body: body)
    http = instance_double(Net::HTTP)
    allow(http).to receive(:use_ssl=)
    allow(http).to receive(:open_timeout=)
    allow(http).to receive(:read_timeout=)
    allow(http).to receive(:write_timeout=)
    allow(http).to receive(:request).and_return(response)
    allow(Net::HTTP).to receive(:new).and_return(http)
    http
  end

  def rpc_body(result)
    JSON.generate(jsonrpc: "2.0", id: 1, result: result)
  end

  let(:blockhash) { "11111111111111111111111111111111" } # 32バイトのBase58
  let(:signature) { Payments::Base58.encode("\x02".b * 64) }

  it "最新ブロックハッシュを返す" do
    http = stub_http(code: 200, body: rpc_body({ value: { blockhash: blockhash } }))

    expect(described_class.new(rpc_url: "https://example.test").latest_blockhash).to eq(blockhash)
    expect(http).to have_received(:request) do |request|
      payload = JSON.parse(request.body)
      expect(payload["method"]).to eq("getLatestBlockhash")
    end
  end

  it "アカウントの存在有無を返す" do
    stub_http(code: 200, body: rpc_body({ value: { lamports: 1 } }))
    expect(described_class.new.account_exists?("addr")).to be(true)

    stub_http(code: 200, body: rpc_body({ value: nil }))
    expect(described_class.new.account_exists?("addr")).to be(false)
  end

  it "トランザクションを送信して署名を返す" do
    http = stub_http(code: 200, body: rpc_body(signature))

    expect(described_class.new.send_transaction("tx-bytes")).to eq(signature)
    expect(http).to have_received(:request) do |request|
      payload = JSON.parse(request.body)
      expect(payload["method"]).to eq("sendTransaction")
      expect(Base64.decode64(payload["params"].first)).to eq("tx-bytes")
      expect(payload["params"].last["encoding"]).to eq("base64")
    end
  end

  it "署名ステータスを返す" do
    stub_http(code: 200, body: rpc_body({ value: [ { confirmationStatus: "confirmed", err: nil } ] }))
    expect(described_class.new.signature_status("sig")["confirmationStatus"]).to eq("confirmed")

    stub_http(code: 200, body: rpc_body({ value: [ nil ] }))
    expect(described_class.new.signature_status("sig")).to be_nil
  end

  it "RPCエラーは理由を含めて例外になる" do
    body = JSON.generate(jsonrpc: "2.0", id: 1,
                         error: { code: -32_002, message: "insufficient funds" })
    stub_http(code: 200, body: body)
    expect { described_class.new.send_transaction("tx") }
      .to raise_error(described_class::Error, /insufficient funds/)
  end

  it "HTTPエラーと読み取れない応答は例外になる" do
    stub_http(code: 500, body: JSON.generate(error: "boom"))
    expect { described_class.new.latest_blockhash }
      .to raise_error(described_class::Error, /HTTP 500/)

    stub_http(code: 200, body: "not json")
    expect { described_class.new.latest_blockhash }
      .to raise_error(described_class::Error, /読み取れません/)
  end

  it "タイムアウトと接続失敗を Error に寄せる" do
    http = stub_http(code: 200, body: "{}")
    allow(http).to receive(:request).and_raise(Net::ReadTimeout)
    expect { described_class.new.latest_blockhash }
      .to raise_error(described_class::Error, /タイムアウト/)

    allow(http).to receive(:request).and_raise(SocketError, "dns")
    expect { described_class.new.latest_blockhash }
      .to raise_error(described_class::Error, /接続できません/)

    allow(http).to receive(:request).and_raise(EOFError)
    expect { described_class.new.latest_blockhash }
      .to raise_error(described_class::Error, /接続できません/)
  end

  it "JSONオブジェクトでない応答とresultが無い応答をErrorにする" do
    [ "[]", '"error"', "null" ].each do |body|
      stub_http(code: 200, body: body)
      expect { described_class.new.latest_blockhash }
        .to raise_error(described_class::Error, /読み取れません/)
    end

    stub_http(code: 200, body: JSON.generate(jsonrpc: "2.0", id: 1))
    expect { described_class.new.latest_blockhash }
      .to raise_error(described_class::Error, /読み取れません/)
  end

  it "errorの形状が不正でもErrorに寄せる" do
    stub_http(code: 200, body: JSON.generate(error: "boom"))
    expect { described_class.new.latest_blockhash }
      .to raise_error(described_class::Error, /devnet RPCがエラーを返しました/)

    stub_http(code: 200, body: JSON.generate(error: { code: -32_002, message: [ "x" ] }))
    expect { described_class.new.latest_blockhash }
      .to raise_error(described_class::Error, /devnet RPCがエラーを返しました/)
  end

  it "ブロックハッシュの形状が不正な応答をErrorにする" do
    [ nil, {}, { value: nil }, { value: {} }, { value: { blockhash: "abc" } },
      { value: { blockhash: "0OIl" } }, { value: { blockhash: 123 } },
      { value: "x" } ].each do |result|
      stub_http(code: 200, body: rpc_body(result))
      expect { described_class.new.latest_blockhash }
        .to raise_error(described_class::Error)
    end
  end

  it "アカウント情報の形状が不正な応答をErrorにする" do
    [ nil, {}, { value: "x" }, { value: [ 1 ] } ].each do |result|
      stub_http(code: 200, body: rpc_body(result))
      expect { described_class.new.account_exists?("addr") }
        .to raise_error(described_class::Error, /読み取れません/)
    end
  end

  it "送信結果の署名形式が不正な応答をErrorにする" do
    [ "signature", nil, 123, blockhash ].each do |result|
      stub_http(code: 200, body: rpc_body(result))
      expect { described_class.new.send_transaction("tx") }
        .to raise_error(described_class::Error, /読み取れません/)
    end
  end

  it "署名ステータスの形状が不正な応答をErrorにする" do
    [ nil, {}, { value: nil }, { value: {} }, { value: [ "confirmed" ] },
      { value: [ { confirmationStatus: "bogus", err: nil } ] } ].each do |result|
      stub_http(code: 200, body: rpc_body(result))
      expect { described_class.new.signature_status("sig") }
        .to raise_error(described_class::Error, /読み取れません/)
    end

    stub_http(code: 200, body: rpc_body({ value: [] }))
    expect(described_class.new.signature_status("sig")).to be_nil
  end

  it "RPC URLが不正でも例外を漏らさずErrorにする" do
    expect { described_class.new(rpc_url: "ht tp://bad url").latest_blockhash }
      .to raise_error(described_class::Error, /接続できません/)
  end
end
