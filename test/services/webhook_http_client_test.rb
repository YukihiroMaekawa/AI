# frozen_string_literal: true

require "test_helper"
require "net/http"

# WebhookHttpClient は外部HTTP通信そのものが責務のため、外部境界である
# Net::HTTP をフェイクに差し替えて検証する（実通信は行わない）。
# 差し替え先へ渡ったリクエストの内容（URL・ヘッダー・ボディ・接続設定）を
# 検証するので、クライアントのリクエスト組み立てが壊れたら落ちる。
class WebhookHttpClientTest < ActiveSupport::TestCase
  # Net::HTTP の代わりに使うフェイク。設定された値を保持し、
  # request で受け取ったリクエストを記録して、固定のレスポンスを返す。
  class FakeHttp
    attr_accessor :use_ssl, :open_timeout, :read_timeout, :write_timeout
    attr_reader :requests

    def initialize(response_code)
      @response = Struct.new(:code).new(response_code)
      @requests = []
    end

    def request(request)
      @requests << request
      @response
    end
  end

  # Net::HTTP.new を一時的に差し替えてブロックを実行する
  # （webhook_delivery_job_test と同じく特異メソッドを退避・復元する方式）。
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

  test "posts the body and headers to the URL and returns the response code as an integer" do
    with_stubbed_http(response_code: "201") do |http, connection|
      response = WebhookHttpClient.post(
        url: "http://example.com:8080/hook",
        body: '{"event":"product.created"}',
        headers: { "Content-Type" => "application/json", "X-Webhook-Event" => "product.created" }
      )

      assert_equal 201, response.code
      assert_equal "example.com", connection[:host]
      assert_equal 8080, connection[:port]

      request = http.requests.sole
      assert_instance_of Net::HTTP::Post, request
      assert_equal "/hook", request.path
      assert_equal '{"event":"product.created"}', request.body
      assert_equal "application/json", request["Content-Type"]
      assert_equal "product.created", request["X-Webhook-Event"]
    end
  end

  test "enables SSL and applies the timeouts for an https URL" do
    with_stubbed_http do |http, connection|
      WebhookHttpClient.post(url: "https://example.com/hook", body: "{}", headers: {})

      assert_equal "example.com", connection[:host]
      assert_equal 443, connection[:port]
      assert http.use_ssl
      assert_equal WebhookHttpClient::OPEN_TIMEOUT_SECONDS, http.open_timeout
      assert_equal WebhookHttpClient::READ_TIMEOUT_SECONDS, http.read_timeout
      assert_equal WebhookHttpClient::WRITE_TIMEOUT_SECONDS, http.write_timeout
    end
  end

  test "does not enable SSL for an http URL" do
    with_stubbed_http do |http, _connection|
      WebhookHttpClient.post(url: "http://example.com/hook", body: "{}", headers: {})

      assert_not http.use_ssl
    end
  end

  test "returns error status codes as-is" do
    with_stubbed_http(response_code: "503") do |_http, _connection|
      response = WebhookHttpClient.post(url: "https://example.com/hook", body: "{}", headers: {})

      assert_equal 503, response.code
    end
  end
end
