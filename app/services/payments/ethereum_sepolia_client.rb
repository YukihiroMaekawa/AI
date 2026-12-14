# frozen_string_literal: true

require "net/http"

# Ethereum Sepolia テストネットの JSON-RPC クライアント。
# チェーンID・nonce・ガス価格の取得、生トランザクション送信、
# レシート取得だけを行う。署名は EthereumSigner が担当し、
# 秘密鍵はこのクライアントへ渡さない。
#
# 接続先は環境変数 ETHEREUM_SEPOLIA_RPC_URL で上書きできる。
# 既定は公開 RPC エンドポイント。
class Payments::EthereumSepoliaClient
  class Error < StandardError; end

  DEFAULT_RPC_URL = "https://ethereum-sepolia-rpc.publicnode.com"
  OPEN_TIMEOUT_SECONDS = 10
  READ_TIMEOUT_SECONDS = 30
  WRITE_TIMEOUT_SECONDS = 10

  def initialize(rpc_url: ENV["ETHEREUM_SEPOLIA_RPC_URL"].presence || DEFAULT_RPC_URL)
    @rpc_url = rpc_url
  end

  def chain_id
    hex_to_int(rpc("eth_chainId", []))
  end

  def transaction_count(address)
    hex_to_int(rpc("eth_getTransactionCount", [ address, "pending" ]))
  end

  def gas_price
    hex_to_int(rpc("eth_gasPrice", []))
  end

  # 署名済み生トランザクションを送信し、トランザクションハッシュを返す
  def send_raw_transaction(raw_transaction)
    rpc("eth_sendRawTransaction", [ raw_transaction ])
  end

  # レシート（未確定なら nil）
  def transaction_receipt(tx_hash)
    rpc("eth_getTransactionReceipt", [ tx_hash ])
  end

  private

  def hex_to_int(hex)
    raise Error, "テストネットAPIの応答を読み取れませんでした" unless hex.is_a?(String)

    hex.to_i(16)
  end

  def rpc(method, params)
    uri = URI.parse(@rpc_url)
    response = build_http(uri).request(build_request(uri, method, params))
    parsed = JSON.parse(response.body.to_s)
    raise Error, "テストネットAPIがエラーを返しました（HTTP #{response.code}）" unless response.code.to_i == 200
    raise Error, rpc_error_message(parsed) if parsed["error"]

    parsed["result"]
  rescue JSON::ParserError
    raise Error, "テストネットAPIの応答を読み取れませんでした"
  rescue Net::OpenTimeout, Net::ReadTimeout, Timeout::Error
    raise Error, "テストネットAPIがタイムアウトしました。時間をおいて再度お試しください"
  rescue SocketError, SystemCallError, OpenSSL::SSL::SSLError => e
    raise Error, "テストネットAPIに接続できませんでした（#{e.class}）"
  end

  def rpc_error_message(parsed)
    message = parsed.dig("error", "message").presence || "不明なエラー"
    "テストネットが送金を拒否しました（#{message}）"
  end

  def build_http(uri)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.open_timeout = OPEN_TIMEOUT_SECONDS
    http.read_timeout = READ_TIMEOUT_SECONDS
    http.write_timeout = WRITE_TIMEOUT_SECONDS
    http
  end

  def build_request(uri, method, params)
    request = Net::HTTP::Post.new(uri)
    request["Content-Type"] = "application/json"
    request.body = JSON.generate(jsonrpc: "2.0", id: 1, method: method, params: params)
    request
  end
end
