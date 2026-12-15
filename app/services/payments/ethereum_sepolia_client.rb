# frozen_string_literal: true

require "net/http"

# Ethereum Sepolia テストネットの JSON-RPC クライアント。
# チェーンID・nonce・ガス価格の取得、生トランザクション送信、
# レシート取得だけを行う。署名は EthereumSigner が担当し、
# 秘密鍵はこのクライアントへ渡さない。
#
# 接続先は環境変数 ETHEREUM_SEPOLIA_RPC_URL で上書きできる。
# 既定は公開 RPC エンドポイント。
#
# RPC の応答は信用しない。形状（JSONオブジェクトであること、
# result の有無、16進数量・ハッシュの形式）が想定と違う応答は
# すべて Error に寄せ、例外を呼び出し側へ漏らさない。
# 送信後に例外が漏れると「送金済みか分からないまま監査も残らない」
# 状態になり、二重送金の誘因になるため。
class Payments::EthereumSepoliaClient
  class Error < StandardError; end

  DEFAULT_RPC_URL = "https://ethereum-sepolia-rpc.publicnode.com"
  OPEN_TIMEOUT_SECONDS = 10
  READ_TIMEOUT_SECONDS = 30
  WRITE_TIMEOUT_SECONDS = 10
  # 16進数量（チェーンID・nonce・ガス価格）。0x＋16進数字のみ。
  # 桁数は256ビット相当までに制限し、異常に大きな値を署名対象にしない
  HEX_QUANTITY_PATTERN = /\A0x[0-9a-fA-F]{1,64}\z/
  TX_HASH_PATTERN = /\A0x[0-9a-fA-F]{64}\z/
  RECEIPT_STATUSES = %w[0x0 0x1].freeze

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
    result = rpc("eth_sendRawTransaction", [ raw_transaction ])
    raise Error, unreadable_message unless result.is_a?(String) && result.match?(TX_HASH_PATTERN)

    result
  end

  # レシート（未確定なら nil）
  def transaction_receipt(tx_hash)
    result = rpc("eth_getTransactionReceipt", [ tx_hash ])
    return nil if result.nil?
    raise Error, unreadable_message unless result.is_a?(Hash)
    raise Error, unreadable_message unless RECEIPT_STATUSES.include?(result["status"])

    result
  end

  private

  def hex_to_int(hex)
    raise Error, unreadable_message unless hex.is_a?(String) && hex.match?(HEX_QUANTITY_PATTERN)

    hex.to_i(16)
  end

  def unreadable_message
    "テストネットAPIの応答を読み取れませんでした"
  end

  def rpc(method, params)
    uri = URI.parse(@rpc_url)
    response = build_http(uri).request(build_request(uri, method, params))
    raise Error, "テストネットAPIがエラーを返しました（HTTP #{response.code}）" unless response.code.to_i == 200

    parsed = parse_body(response.body)
    raise Error, rpc_error_message(parsed["error"]) if parsed["error"]
    raise Error, unreadable_message unless parsed.key?("result")

    parsed["result"]
  rescue JSON::ParserError
    raise Error, unreadable_message
  rescue Net::OpenTimeout, Net::ReadTimeout, Timeout::Error
    raise Error, "テストネットAPIがタイムアウトしました。時間をおいて再度お試しください"
  rescue SocketError, SystemCallError, OpenSSL::SSL::SSLError, EOFError,
         Net::HTTPBadResponse, URI::Error => e
    raise Error, "テストネットAPIに接続できませんでした（#{e.class}）"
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
    message = "不明なエラー" unless message.is_a?(String) && message.present?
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
