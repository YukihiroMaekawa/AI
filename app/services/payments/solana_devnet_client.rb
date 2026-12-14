# frozen_string_literal: true

require "net/http"
require "base64"

# Solana devnet の JSON-RPC クライアント。
# ブロックハッシュ取得、アカウント存在確認、トランザクション送信と
# 署名ステータス確認だけを行う。署名は SolanaSigner が担当し、
# 秘密鍵はこのクライアントへ渡さない。
#
# 接続先は環境変数 SOLANA_DEVNET_RPC_URL で上書きできる。
# 既定は公式の devnet エンドポイント。
class Payments::SolanaDevnetClient
  class Error < StandardError; end

  DEFAULT_RPC_URL = "https://api.devnet.solana.com"
  OPEN_TIMEOUT_SECONDS = 10
  READ_TIMEOUT_SECONDS = 30
  WRITE_TIMEOUT_SECONDS = 10

  def initialize(rpc_url: ENV["SOLANA_DEVNET_RPC_URL"].presence || DEFAULT_RPC_URL)
    @rpc_url = rpc_url
  end

  # 最新ブロックハッシュ（Base58文字列）を返す
  def latest_blockhash
    result = rpc("getLatestBlockhash", [ { commitment: "finalized" } ])
    blockhash = result.dig("value", "blockhash")
    raise Error, "ブロックハッシュを取得できませんでした" if blockhash.blank?

    blockhash
  end

  def account_exists?(address)
    result = rpc("getAccountInfo", [ address, { commitment: "confirmed" } ])
    !result["value"].nil?
  end

  # 署名済みトランザクション（バイト列）を送信し、署名（Base58文字列）を返す
  def send_transaction(transaction_bytes)
    rpc("sendTransaction", [
      Base64.strict_encode64(transaction_bytes),
      { encoding: "base64", preflightCommitment: "confirmed" }
    ])
  end

  # 署名のステータスを返す。未確認なら nil、失敗していれば err を含む
  def signature_status(signature)
    result = rpc("getSignatureStatuses", [ [ signature ], { searchTransactionHistory: true } ])
    result.dig("value", 0)
  end

  private

  def rpc(method, params)
    uri = URI.parse(@rpc_url)
    response = build_http(uri).request(build_request(uri, method, params))
    parsed = JSON.parse(response.body.to_s)
    raise Error, "devnet RPCがエラーを返しました（HTTP #{response.code}）" unless response.code.to_i == 200
    raise Error, rpc_error_message(parsed["error"]) if parsed["error"]

    parsed["result"]
  rescue JSON::ParserError
    raise Error, "devnet RPCの応答を読み取れませんでした"
  rescue Net::OpenTimeout, Net::ReadTimeout, Timeout::Error
    raise Error, "devnet RPCがタイムアウトしました。時間をおいて再度お試しください"
  rescue SocketError, SystemCallError, OpenSSL::SSL::SSLError => e
    raise Error, "devnet RPCに接続できませんでした（#{e.class}）"
  end

  def rpc_error_message(error)
    message = error.is_a?(Hash) ? error["message"] : nil
    message.present? ? "devnet RPCがエラーを返しました（#{message}）" : "devnet RPCがエラーを返しました"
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
