# frozen_string_literal: true

require "net/http"

# Webhook 送信専用の HTTP クライアント。POST で JSON を送り、
# レスポンスコードだけを返す（ボディは判定に使わない）。
# ネットワークエラーやタイムアウトは例外として呼び出し側へ伝える。
# 呼び出し側（WebhookSender）はインスタンスを注入して使う
# （テストでは instance_double に差し替えられる）。
class WebhookHttpClient
  Response = Struct.new(:code)

  OPEN_TIMEOUT_SECONDS = 5
  READ_TIMEOUT_SECONDS = 10
  WRITE_TIMEOUT_SECONDS = 5

  def self.post(url:, body:, headers:)
    new.post(url: url, body: body, headers: headers)
  end

  def post(url:, body:, headers:)
    uri = URI.parse(url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.open_timeout = OPEN_TIMEOUT_SECONDS
    http.read_timeout = READ_TIMEOUT_SECONDS
    http.write_timeout = WRITE_TIMEOUT_SECONDS

    request = Net::HTTP::Post.new(uri)
    headers.each { |name, value| request[name] = value }
    request.body = body

    Response.new(http.request(request).code.to_i)
  end
end
