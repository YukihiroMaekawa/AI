# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::EthereumSepoliaClient do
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

  it "チェーンIDを16進から整数へ変換して返す" do
    http = stub_http(code: 200, body: JSON.generate(jsonrpc: "2.0", id: 1, result: "0xaa36a7"))

    expect(described_class.new.chain_id).to eq(11_155_111)
    expect(http).to have_received(:request) do |request|
      payload = JSON.parse(request.body)
      expect(payload["method"]).to eq("eth_chainId")
    end
  end

  it "生トランザクションを送信してハッシュを返す" do
    http = stub_http(code: 200, body: JSON.generate(result: "0x#{"ab" * 32}"))

    expect(described_class.new.send_raw_transaction("0xf86c")).to eq("0x#{"ab" * 32}")
    expect(http).to have_received(:request) do |request|
      payload = JSON.parse(request.body)
      expect(payload["method"]).to eq("eth_sendRawTransaction")
      expect(payload["params"]).to eq([ "0xf86c" ])
    end
  end

  it "nonceとガス価格とレシートを取得する" do
    stub_http(code: 200, body: JSON.generate(result: "0x2a"))
    client = described_class.new
    expect(client.transaction_count("0xabc")).to eq(42)
    expect(client.gas_price).to eq(42)

    stub_http(code: 200, body: JSON.generate(result: nil))
    expect(client.transaction_receipt("0xhash")).to be_nil
  end

  it "JSON-RPCエラーをErrorにする" do
    stub_http(code: 200,
              body: JSON.generate(error: { code: -32_000, message: "insufficient funds" }))
    expect { described_class.new.send_raw_transaction("0xf86c") }
      .to raise_error(described_class::Error, /insufficient funds/)
  end

  it "HTTPエラーと読み取れない応答をErrorにする" do
    stub_http(code: 500, body: JSON.generate(error: "boom"))
    expect { described_class.new.chain_id }
      .to raise_error(described_class::Error, /HTTP 500/)

    stub_http(code: 200, body: "not json")
    expect { described_class.new.chain_id }
      .to raise_error(described_class::Error, /読み取れません/)
  end

  it "タイムアウトと接続失敗をErrorにする" do
    http = stub_http(code: 200, body: "{}")
    allow(http).to receive(:request).and_raise(Net::ReadTimeout)
    expect { described_class.new.chain_id }
      .to raise_error(described_class::Error, /タイムアウト/)

    allow(http).to receive(:request).and_raise(SocketError, "dns")
    expect { described_class.new.chain_id }
      .to raise_error(described_class::Error, /接続できません/)
  end
end
