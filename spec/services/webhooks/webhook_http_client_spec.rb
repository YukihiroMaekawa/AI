# frozen_string_literal: true

require "rails_helper"
require "net/http"

# Webhooks::HttpClient は外部HTTP通信そのものが責務のため、外部境界である
# Net::HTTP を検証付きダブル（instance_double）に差し替えて検証する
# （実通信は行わない。AiAssistant::GeminiClient のspecと同じ作法）。
# 差し替え先へ渡ったリクエストの内容（URL・ヘッダー・ボディ・接続設定）を
# 検証するので、クライアントのリクエスト組み立てが壊れたら落ちる。
RSpec.describe Webhooks::HttpClient do
  # 送信先検査（SSRF 対策）は Webhooks::UrlGuard の責務で、ここでは
  # 検査済み IP を返すダブルに差し替える（判定自体は spec/unit で検証）。
  def client_with_guard(ip: "93.184.216.34")
    guard = instance_double(Webhooks::UrlGuard, delivery_ip!: ip)
    described_class.new(guard: guard)
  end
  # Net::HTTP.new を検証付きダブルへ差し替える。
  # 戻り値はダブルで、接続設定の setter と request の呼び出しを検証できる。
  def stub_http(response_code: "200")
    response = instance_double(Net::HTTPResponse, code: response_code)
    http = instance_double(Net::HTTP)
    allow(http).to receive(:use_ssl=)
    allow(http).to receive(:open_timeout=)
    allow(http).to receive(:read_timeout=)
    allow(http).to receive(:write_timeout=)
    allow(http).to receive(:request).and_return(response)
    allow(Net::HTTP).to receive(:new).and_return(http)
    http
  end

  it "posts the body and headers to the URL and returns the response code as an integer" do
    http = stub_http(response_code: "201")

    response = client_with_guard.post(
      url: "http://example.com:8080/hook",
      body: '{"event":"product.created"}',
      headers: { "Content-Type" => "application/json", "X-Webhook-Event" => "product.created" }
    )

    expect(response.code).to eq(201)
    # 検査済み IP へ接続を固定し、環境変数プロキシ（第3引数）は使わない
    expect(Net::HTTP).to have_received(:new).with("example.com", 8080, nil, ipaddr: "93.184.216.34")
    expect(http).to have_received(:request) do |request|
      expect(request).to be_instance_of(Net::HTTP::Post)
      expect(request.path).to eq("/hook")
      expect(request.body).to eq('{"event":"product.created"}')
      expect(request["Content-Type"]).to eq("application/json")
      expect(request["X-Webhook-Event"]).to eq("product.created")
    end
  end

  it "enables SSL and applies the timeouts for an https URL" do
    http = stub_http

    client_with_guard.post(url: "https://example.com/hook", body: "{}", headers: {})

    expect(Net::HTTP).to have_received(:new).with("example.com", 443, nil, ipaddr: "93.184.216.34")
    expect(http).to have_received(:use_ssl=).with(true)
    expect(http).to have_received(:open_timeout=).with(5) # 仕様: 接続タイムアウト5秒
    expect(http).to have_received(:read_timeout=).with(10) # 仕様: 読み取りタイムアウト10秒
    expect(http).to have_received(:write_timeout=).with(5) # 仕様: 書き込みタイムアウト5秒
  end

  it "does not enable SSL for an http URL" do
    http = stub_http

    client_with_guard.post(url: "http://example.com/hook", body: "{}", headers: {})

    expect(http).to have_received(:use_ssl=).with(false)
  end

  it "returns error status codes as-is" do
    stub_http(response_code: "503")

    response = client_with_guard.post(url: "https://example.com/hook", body: "{}", headers: {})

    expect(response.code).to eq(503)
  end

  it "does not connect when the guard blocks the destination (SSRF protection)" do
    stub_http
    guard = instance_double(Webhooks::UrlGuard)
    allow(guard).to receive(:delivery_ip!)
      .and_raise(Webhooks::UrlGuard::BlockedError, "送信先が内部アドレスのため送信を中止しました")

    expect {
      described_class.new(guard: guard).post(url: "http://127.0.0.1/hook", body: "{}", headers: {})
    }.to raise_error(Webhooks::UrlGuard::BlockedError)
    expect(Net::HTTP).not_to have_received(:new)
  end
end
