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
#
# RPC の応答は信用しない。形状（JSONオブジェクトであること、
# result の有無、ブロックハッシュ・署名の形式）が想定と違う応答は
# すべて Error に寄せ、例外を呼び出し側へ漏らさない。
# 送信後に例外が漏れると「送金済みか分からないまま監査も残らない」
# 状態になり、二重送金の誘因になるため。
class Payments::SolanaDevnetClient
  class Error < StandardError; end

  DEFAULT_RPC_URL = "https://api.devnet.solana.com"
  OPEN_TIMEOUT_SECONDS = 10
  READ_TIMEOUT_SECONDS = 30
  WRITE_TIMEOUT_SECONDS = 10
  BLOCKHASH_BYTES = 32
  SIGNATURE_BYTES = 64
  CONFIRMATION_STATUSES = %w[processed confirmed finalized].freeze

  def initialize(rpc_url: ENV["SOLANA_DEVNET_RPC_URL"].presence || DEFAULT_RPC_URL)
    @rpc_url = rpc_url
  end

  # 最新ブロックハッシュ（Base58文字列）を返す
  def latest_blockhash
    value = result_value(rpc("getLatestBlockhash", [ { commitment: "finalized" } ]))
    blockhash = value.is_a?(Hash) ? value["blockhash"] : nil
    raise Error, "ブロックハッシュを取得できませんでした" unless base58_bytes?(blockhash, BLOCKHASH_BYTES)

    blockhash
  end

  def account_exists?(address)
    result = rpc("getAccountInfo", [ address, { commitment: "confirmed" } ])
    value = result_value(result)
    raise Error, unreadable_message unless value.nil? || value.is_a?(Hash)

    !value.nil?
  end

  # 署名済みトランザクション（バイト列）を送信し、署名（Base58文字列）を返す
  def send_transaction(transaction_bytes)
    result = rpc("sendTransaction", [
      Base64.strict_encode64(transaction_bytes),
      { encoding: "base64", preflightCommitment: "confirmed" }
    ])
    raise Error, unreadable_message unless base58_bytes?(result, SIGNATURE_BYTES)

    result
  end

  # 署名のステータスを返す。未確認なら nil、失敗していれば err を含む
  def signature_status(signature)
    result = rpc("getSignatureStatuses", [ [ signature ], { searchTransactionHistory: true } ])
    value = result_value(result)
    raise Error, unreadable_message unless value.is_a?(Array)

    status = value.first
    return nil if status.nil?
    raise Error, unreadable_message unless status.is_a?(Hash)
    unless status["confirmationStatus"].nil? ||
           CONFIRMATION_STATUSES.include?(status["confirmationStatus"])
      raise Error, unreadable_message
    end

    status
  end

  private

  # result は { context:, value: } 形式。value キーが無ければ形状不正
  def result_value(result)
    raise Error, unreadable_message unless result.is_a?(Hash) && result.key?("value")

    result["value"]
  end

  def base58_bytes?(string, bytes)
    return false unless string.is_a?(String)

    decoded = Payments::Base58.decode(string)
    !decoded.nil? && decoded.bytesize == bytes
  end

  def unreadable_message
    "devnet RPCの応答を読み取れませんでした"
  end

  def rpc(method, params)
    uri = URI.parse(@rpc_url)
    response = build_http(uri).request(build_request(uri, method, params))
    raise Error, "devnet RPCがエラーを返しました（HTTP #{response.code}）" unless response.code.to_i == 200

    parsed = parse_body(response.body)
    raise Error, rpc_error_message(parsed["error"]) if parsed["error"]
    raise Error, unreadable_message unless parsed.key?("result")

    parsed["result"]
  rescue JSON::ParserError
    raise Error, unreadable_message
  rescue Net::OpenTimeout, Net::ReadTimeout, Timeout::Error
    raise Error, "devnet RPCがタイムアウトしました。時間をおいて再度お試しください"
  rescue SocketError, SystemCallError, OpenSSL::SSL::SSLError, EOFError,
         Net::HTTPBadResponse, URI::Error => e
    raise Error, "devnet RPCに接続できませんでした（#{e.class}）"
  end

  # 応答本文は JSON オブジェクトでなければ形状不正として扱う
  # （配列や文字列だと parsed["error"] が例外や部分一致になる）
  def parse_body(body)
    parsed = JSON.parse(body.to_s)
    raise Error, unreadable_message unless parsed.is_a?(Hash)

    parsed
  end

  def rpc_error_message(error)
    message = error.is_a?(Hash) ? error["message"] : nil
    message = nil unless message.is_a?(String) && message.present?
    message ? "devnet RPCがエラーを返しました（#{message}）" : "devnet RPCがエラーを返しました"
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
