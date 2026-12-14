# frozen_string_literal: true

require "net/http"

# TRON テストネット（Nile）の HTTP API クライアント。
# トランザクション作成（triggersmartcontract）と送信
# （broadcasttransaction）だけを行う。署名は TronSigner が担当し、
# 秘密鍵はこのクライアントへ渡さない。
#
# 接続先は環境変数 TRON_TESTNET_API_URL で上書きできる。
# 既定は公式の Nile エンドポイント。
class Payments::TronTestnetClient
  class Error < StandardError; end

  DEFAULT_API_URL = "https://nile.trongrid.io"
  OPEN_TIMEOUT_SECONDS = 10
  READ_TIMEOUT_SECONDS = 30
  WRITE_TIMEOUT_SECONDS = 10

  def initialize(api_url: ENV["TRON_TESTNET_API_URL"].presence || DEFAULT_API_URL)
    @api_url = api_url.sub(%r{/+\z}, "")
  end

  # TRC-20 transfer のトランザクションを作成し、応答 JSON を返す
  def trigger_transfer(owner_address:, contract_address:, parameter:, fee_limit:)
    post("/wallet/triggersmartcontract", {
      owner_address: owner_address,
      contract_address: contract_address,
      function_selector: "transfer(address,uint256)",
      parameter: parameter,
      fee_limit: fee_limit,
      call_value: 0,
      visible: true
    })
  end

  # 署名済みトランザクションを送信し、応答 JSON を返す
  def broadcast(transaction)
    post("/wallet/broadcasttransaction", transaction)
  end

  private

  def post(path, body)
    uri = URI.parse("#{@api_url}#{path}")
    response = build_http(uri).request(build_request(uri, body))
    parsed = JSON.parse(response.body.to_s)
    raise Error, "テストネットAPIがエラーを返しました（HTTP #{response.code}）" unless response.code.to_i == 200

    parsed
  rescue JSON::ParserError
    raise Error, "テストネットAPIの応答を読み取れませんでした"
  rescue Net::OpenTimeout, Net::ReadTimeout, Timeout::Error
    raise Error, "テストネットAPIがタイムアウトしました。時間をおいて再度お試しください"
  rescue SocketError, SystemCallError, OpenSSL::SSL::SSLError => e
    raise Error, "テストネットAPIに接続できませんでした（#{e.class}）"
  end

  def build_http(uri)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.open_timeout = OPEN_TIMEOUT_SECONDS
    http.read_timeout = READ_TIMEOUT_SECONDS
    http.write_timeout = WRITE_TIMEOUT_SECONDS
    http
  end

  def build_request(uri, body)
    request = Net::HTTP::Post.new(uri)
    request["Content-Type"] = "application/json"
    request.body = JSON.generate(body)
    request
  end
end
