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

  it "最新ブロックハッシュを返す" do
    http = stub_http(code: 200, body: rpc_body({ value: { blockhash: "abc" } }))

    expect(described_class.new(rpc_url: "https://example.test").latest_blockhash).to eq("abc")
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
    http = stub_http(code: 200, body: rpc_body("signature"))

    expect(described_class.new.send_transaction("tx-bytes")).to eq("signature")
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
  end
end
