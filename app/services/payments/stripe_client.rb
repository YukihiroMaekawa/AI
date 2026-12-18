# frozen_string_literal: true

require "net/http"

# Stripe API 専用の HTTP クライアント（Checkout Session の作成のみ）。
# シークレットキーは環境変数 STRIPE_SECRET_KEY から読み、未設定なら
# enabled? が false（画面は無効表示、決済開始不可。GEMINI_API_KEY と
# 同じ fail-closed）。テスト環境前提で、テストキー（sk_test_...）の
# 利用を想定する。カード情報は Stripe のホスト型 Checkout 画面で
# 入力され、このシステムには届かない。キーは画面へ渡さない。
#
# 設定はコンストラクタで注入でき、既定は環境変数。呼び出し側
# （Payments::CardPaymentCheckout）はインスタンスを注入して使う
# （テストでは instance_double に差し替えられる）。
class Payments::StripeClient
  # 画面に理由を出せるよう、失敗の種類を分けて伝える
  class Error < StandardError
    attr_reader :kind

    def initialize(kind, message)
      @kind = kind
      super(message)
    end
  end

  ENDPOINT = "https://api.stripe.com/v1"
  OPEN_TIMEOUT_SECONDS = 10
  READ_TIMEOUT_SECONDS = 30
  WRITE_TIMEOUT_SECONDS = 10

  # 画面表示・決済可否の判定用。設定の有無だけを見るクラスメソッド
  def self.enabled?
    new.enabled?
  end

  def initialize(secret_key: ENV["STRIPE_SECRET_KEY"])
    @secret_key = secret_key
  end

  def enabled?
    @secret_key.present?
  end

  # Checkout Session を作成し、{ "id" => ..., "url" => ... } を含む
  # パース済み JSON を返す。金額は円（JPY は最小単位＝円）の整数。
  def create_checkout_session(amount:, order_number:, success_url:, cancel_url:)
    raise Error.new(:not_configured, "STRIPE_SECRET_KEY が設定されていません") unless enabled?

    uri = URI.parse("#{ENDPOINT}/checkout/sessions")
    request = build_request(uri, amount: amount, order_number: order_number,
                                 success_url: success_url, cancel_url: cancel_url)
    handle_response(build_http(uri).request(request))
  rescue Error
    raise
  rescue Net::OpenTimeout, Net::ReadTimeout, Timeout::Error
    raise Error.new(:timeout, "Stripe API がタイムアウトしました。時間をおいて再度お試しください")
  rescue SocketError, SystemCallError, OpenSSL::SSL::SSLError => e
    raise Error.new(:network, "Stripe API に接続できませんでした（#{e.class}）")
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

  def build_request(uri, amount:, order_number:, success_url:, cancel_url:)
    request = Net::HTTP::Post.new(uri)
    request.basic_auth(@secret_key, "")
    # Stripe API は form 形式（ネストはブラケット記法）で受け取る
    request.set_form_data(
      "mode" => "payment",
      "success_url" => success_url,
      "cancel_url" => cancel_url,
      "client_reference_id" => order_number,
      "metadata[order_number]" => order_number,
      "line_items[0][quantity]" => 1,
      "line_items[0][price_data][currency]" => "jpy",
      "line_items[0][price_data][unit_amount]" => amount,
      "line_items[0][price_data][product_data][name]" => "注文 #{order_number}"
    )
    request
  end

  def handle_response(response)
    body = JSON.parse(response.body.to_s)
    return body if response.code.to_i == 200

    message = body.dig("error", "message").presence || "HTTP #{response.code}"
    case response.code.to_i
    when 400, 401, 403, 404
      raise Error.new(:invalid_request,
                      "Stripe API の設定に問題があります（#{message}）。" \
                      "STRIPE_SECRET_KEY を確認してください")
    else
      raise Error.new(:api_error, "Stripe API でエラーが発生しました（#{message}）")
    end
  rescue JSON::ParserError
    raise Error.new(:api_error, "Stripe API の応答を読み取れませんでした（HTTP #{response.code}）")
  end
end
