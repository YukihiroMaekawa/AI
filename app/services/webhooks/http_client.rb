# frozen_string_literal: true

require "net/http"

# Webhook 送信専用の HTTP クライアント。POST で JSON を送り、
# レスポンスコードだけを返す（ボディは判定に使わない）。
# ネットワークエラーやタイムアウトは例外として呼び出し側へ伝える。
# 呼び出し側（Webhooks::Sender）はインスタンスを注入して使う
# （テストでは instance_double に差し替えられる）。
#
# SSRF 対策として、送信直前に Webhooks::UrlGuard で解決結果を検査し、
# 検査した IP アドレスそのものへ接続する（DNS rebinding 対策）。
# 環境変数のプロキシは、解決先の検査を迂回するため使わない。
# リダイレクトは追跡しない（3xx は失敗として扱う）。
class Webhooks::HttpClient
  Response = Struct.new(:code)

  OPEN_TIMEOUT_SECONDS = 5
  READ_TIMEOUT_SECONDS = 10
  WRITE_TIMEOUT_SECONDS = 5

  def self.post(url:, body:, headers:)
    new.post(url: url, body: body, headers: headers)
  end

  def initialize(guard: Webhooks::UrlGuard.new)
    @guard = guard
  end

  def post(url:, body:, headers:)
    uri = URI.parse(url)
    ipaddr = @guard.delivery_ip!(url)
    http = Net::HTTP.new(uri.hostname, uri.port, nil, ipaddr: ipaddr)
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
