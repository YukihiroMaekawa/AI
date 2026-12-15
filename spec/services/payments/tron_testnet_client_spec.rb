# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::TronTestnetClient do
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

  it "triggers a transfer and returns parsed JSON" do
    http = stub_http(code: 200, body: JSON.generate(result: { result: true }))

    result = described_class.new(api_url: "https://example.test/").trigger_transfer(
      owner_address: "TOwner", contract_address: "TContract",
      parameter: "00", fee_limit: 100
    )

    expect(result).to eq("result" => { "result" => true })
    expect(http).to have_received(:request) do |request|
      expect(request.uri.to_s).to eq("https://example.test/wallet/triggersmartcontract")
      payload = JSON.parse(request.body)
      expect(payload["function_selector"]).to eq("transfer(address,uint256)")
      expect(payload["visible"]).to be(true)
    end
  end

  it "broadcasts a signed transaction" do
    http = stub_http(code: 200, body: JSON.generate(result: true, txid: "ab"))

    result = described_class.new.broadcast({ "txID" => "ab", "signature" => [ "sig" ] })

    expect(result).to eq("result" => true, "txid" => "ab")
    expect(http).to have_received(:request) do |request|
      expect(request.uri.to_s).to end_with("/wallet/broadcasttransaction")
    end
  end

  it "raises on HTTP errors" do
    stub_http(code: 500, body: JSON.generate(error: "boom"))
    expect { described_class.new.broadcast({}) }
      .to raise_error(described_class::Error, /HTTP 500/)
  end

  it "raises on unparsable responses" do
    stub_http(code: 200, body: "not json")
    expect { described_class.new.broadcast({}) }
      .to raise_error(described_class::Error, /読み取れません/)
  end

  it "maps timeouts and connection failures to Error" do
    http = stub_http(code: 200, body: "{}")
    allow(http).to receive(:request).and_raise(Net::ReadTimeout)
    expect { described_class.new.broadcast({}) }
      .to raise_error(described_class::Error, /タイムアウト/)

    allow(http).to receive(:request).and_raise(SocketError, "dns")
    expect { described_class.new.broadcast({}) }
      .to raise_error(described_class::Error, /接続できません/)

    allow(http).to receive(:request).and_raise(EOFError)
    expect { described_class.new.broadcast({}) }
      .to raise_error(described_class::Error, /接続できません/)
  end

  it "raises on HTTP errors with a non-JSON body" do
    stub_http(code: 502, body: "<html>Bad Gateway</html>")
    expect { described_class.new.broadcast({}) }
      .to raise_error(described_class::Error, /HTTP 502/)
  end

  it "raises on responses that are not JSON objects" do
    [ "[]", '"result"', "123", "null", "true" ].each do |body|
      stub_http(code: 200, body: body)
      expect { described_class.new.broadcast({}) }
        .to raise_error(described_class::Error, /読み取れません/)
    end
  end

  it "raises Error instead of leaking exceptions for a bad API URL" do
    expect { described_class.new(api_url: "ht tp://bad url").broadcast({}) }
      .to raise_error(described_class::Error, /接続できません/)
  end
end
