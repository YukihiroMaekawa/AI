# frozen_string_literal: true

require "rails_helper"
require "net/http"

# WebhookHttpClient は外部HTTP通信そのものが責務のため、外部境界である
# Net::HTTP をフェイクに差し替えて検証する（実通信は行わない）。
# 差し替え先へ渡ったリクエストの内容（URL・ヘッダー・ボディ・接続設定）を
# 検証するので、クライアントのリクエスト組み立てが壊れたら落ちる。
RSpec.describe WebhookHttpClient do
  # Net::HTTP.new を一時的に差し替えてブロックを実行する
  # （特異メソッドを退避・復元する方式。RSpec のスタブは Net::HTTP.new の
  #   キーワード引数まわりで実物と食い違いやすいため、手書きで差し替える）。
  # ブロックにはフェイクと、Net::HTTP.new に渡った引数（host / port）が渡る。
  def with_stubbed_http(response_code: "200")
    fake = FakeHttp.new(response_code)
    connection = {}
    original = Net::HTTP.method(:new)
    Net::HTTP.define_singleton_method(:new) do |host, port|
      connection[:host] = host
      connection[:port] = port
      fake
    end
    begin
      yield fake, connection
    ensure
      Net::HTTP.define_singleton_method(:new, original)
    end
  end

  it "posts the body and headers to the URL and returns the response code as an integer" do
    with_stubbed_http(response_code: "201") do |http, connection|
      response = WebhookHttpClient.post(
        url: "http://example.com:8080/hook",
        body: '{"event":"product.created"}',
        headers: { "Content-Type" => "application/json", "X-Webhook-Event" => "product.created" }
      )

      expect(response.code).to eq(201)
      expect(connection[:host]).to eq("example.com")
      expect(connection[:port]).to eq(8080)

      request = http.requests.sole
      expect(request).to be_instance_of(Net::HTTP::Post)
      expect(request.path).to eq("/hook")
      expect(request.body).to eq('{"event":"product.created"}')
      expect(request["Content-Type"]).to eq("application/json")
      expect(request["X-Webhook-Event"]).to eq("product.created")
    end
  end

  it "enables SSL and applies the timeouts for an https URL" do
    with_stubbed_http do |http, connection|
      WebhookHttpClient.post(url: "https://example.com/hook", body: "{}", headers: {})

      expect(connection[:host]).to eq("example.com")
      expect(connection[:port]).to eq(443)
      expect(http.use_ssl).to be_truthy
      expect(http.open_timeout).to eq(5) # 仕様: 接続タイムアウト5秒
      expect(http.read_timeout).to eq(10) # 仕様: 読み取りタイムアウト10秒
      expect(http.write_timeout).to eq(5) # 仕様: 書き込みタイムアウト5秒
    end
  end

  it "does not enable SSL for an http URL" do
    with_stubbed_http do |http, _connection|
      WebhookHttpClient.post(url: "http://example.com/hook", body: "{}", headers: {})

      expect(http.use_ssl).to be_falsey
    end
  end

  it "returns error status codes as-is" do
    with_stubbed_http(response_code: "503") do |_http, _connection|
      response = WebhookHttpClient.post(url: "https://example.com/hook", body: "{}", headers: {})

      expect(response.code).to eq(503)
    end
  end
end
