# frozen_string_literal: true

require "net/http"

# Gemini API（generateContent）専用の HTTP クライアント。
# APIキーは環境変数 GEMINI_API_KEY から読み、未設定なら enabled? が false
# （画面は無効表示、送信不可。公開APIのキー未設定時と同じ fail-closed）。
# モデルは環境変数 GEMINI_MODEL で上書きでき、既定は無料枠で使える
# gemini-3.5-flash-lite。呼び出しはサーバー側のみで、キーは画面へ渡さない。
#
# 設定（APIキー・モデル）はコンストラクタで注入でき、既定は環境変数。
# 呼び出し側（AiAssistant::Responder）はインスタンスを注入して使う
# （テストでは instance_double に差し替えられる）。
class AiAssistant::GeminiClient
  # 画面に理由を出せるよう、失敗の種類を分けて伝える
  class Error < StandardError
    attr_reader :kind

    def initialize(kind, message)
      @kind = kind
      super(message)
    end
  end

  ENDPOINT = "https://generativelanguage.googleapis.com/v1beta/models"
  DEFAULT_MODEL = "gemini-3.5-flash-lite"
  OPEN_TIMEOUT_SECONDS = 10
  READ_TIMEOUT_SECONDS = 60
  WRITE_TIMEOUT_SECONDS = 10

  # 画面表示・送信可否の判定用。設定の有無だけを見るクラスメソッド
  def self.enabled?
    new.enabled?
  end

  def self.model
    new.model
  end

  def initialize(api_key: ENV["GEMINI_API_KEY"],
                 model: ENV["GEMINI_MODEL"].presence || DEFAULT_MODEL)
    @api_key = api_key
    @model = model
  end

  def enabled?
    @api_key.present?
  end

  attr_reader :model

  # contents / tools を渡して generateContent を呼び、パース済み JSON を返す。
  # HTTP エラー・通信エラーは Error（kind 付き）に寄せる。
  def generate_content(contents:, system_instruction:, tools:)
    raise Error.new(:not_configured, "GEMINI_API_KEY が設定されていません") unless enabled?

    uri = URI.parse("#{ENDPOINT}/#{model}:generateContent")
    request = build_request(uri, contents: contents,
                                 system_instruction: system_instruction, tools: tools)
    handle_response(build_http(uri).request(request))
  rescue Error
    raise
  rescue Net::OpenTimeout, Net::ReadTimeout, Timeout::Error
    raise Error.new(:timeout, "Gemini API がタイムアウトしました。時間をおいて再度お試しください")
  rescue SocketError, SystemCallError, OpenSSL::SSL::SSLError => e
    raise Error.new(:network, "Gemini API に接続できませんでした（#{e.class}）")
  end

  private

  def build_http(uri)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.open_timeout = OPEN_TIMEOUT_SECONDS
    http.read_timeout = READ_TIMEOUT_SECONDS
    http.write_timeout = WRITE_TIMEOUT_SECONDS
    http
  end

  def build_request(uri, contents:, system_instruction:, tools:)
    request = Net::HTTP::Post.new(uri)
    request["Content-Type"] = "application/json"
    request["x-goog-api-key"] = @api_key
    payload = {
      systemInstruction: { parts: [ { text: system_instruction } ] },
      contents: contents
    }
    # 定期レポートのようにツールを使わない文章化では tools 自体を送らない
    payload[:tools] = [ { functionDeclarations: tools } ] if tools.present?
    request.body = JSON.generate(payload)
    request
  end

  def handle_response(response)
    body = JSON.parse(response.body.to_s)
    return body if response.code.to_i == 200

    message = body.dig("error", "message").presence || "HTTP #{response.code}"
    status = response.code.to_i
    if status == 429
      raise Error.new(:rate_limited,
                      "Gemini API の利用上限（無料枠）に達しました。時間をおいて再度お試しください")
    end
    if [ 400, 401, 403, 404 ].include?(status)
      raise Error.new(:invalid_request,
                      "Gemini API の設定に問題があります（#{message}）。" \
                      "APIキーとモデル名（GEMINI_MODEL）を確認してください")
    end

    raise Error.new(:api_error, "Gemini API でエラーが発生しました（#{message}）")
  rescue JSON::ParserError
    raise Error.new(:api_error, "Gemini API の応答を読み取れませんでした（HTTP #{response.code}）")
  end
end
