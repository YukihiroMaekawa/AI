# frozen_string_literal: true

require "net/http"

# Stripe API 専用の HTTP クライアント。
# シークレットキーは環境変数 STRIPE_SECRET_KEY から読み、未設定なら
# enabled? が false（画面は無効表示、カード登録・決済不可。
# GEMINI_API_KEY と同じ fail-closed）。テスト環境前提で、テストキー
# （sk_test_...）の利用を想定する。カード情報は Stripe のホスト型
# Checkout 画面で入力され、このシステムには届かない。保存するのは
# Stripe Customer / PaymentMethod のIDだけ。キーは画面へ渡さない。
#
# 設定はコンストラクタで注入でき、既定は環境変数。呼び出し側
# （Payments 配下のサービス）はインスタンスを注入して使う
# （テストでは instance_double に差し替えられる）。
class Payments::StripeClient
  # 画面・履歴に理由を出せるよう、失敗の種類を分けて伝える。
  # カード拒否（402）では error.payment_intent のIDを保持する
  class Error < StandardError
    attr_reader :kind, :payment_intent_id

    def initialize(kind, message, payment_intent_id: nil)
      @kind = kind
      @payment_intent_id = payment_intent_id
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

  # カード登録用の Checkout Session（setup モード）を作成し、
  # { "id" => ..., "url" => ... } を含むパース済み JSON を返す。
  # 金額は発生せず、入力されたカードは Stripe Customer に保存される
  def create_setup_checkout_session(order_number:, success_url:, cancel_url:,
                                    customer_id: nil)
    params = {
      "mode" => "setup",
      "payment_method_types[0]" => "card",
      "success_url" => success_url,
      "cancel_url" => cancel_url,
      "client_reference_id" => order_number,
      "metadata[order_number]" => order_number,
      "setup_intent_data[metadata][order_number]" => order_number
    }
    params["customer"] = customer_id if customer_id.present?
    post("/checkout/sessions", params)
  end

  # Checkout Session を SetupIntent 付きで取得する（カード登録完了の確認用）
  def retrieve_checkout_session(session_id)
    get("/checkout/sessions/#{session_id}", "expand[0]" => "setup_intent")
  end

  # PaymentIntent を作成して即時確定する。
  # - 1円与信: capture_method: "manual"（請求せず枠だけ押さえる）
  # - 出庫後決済: capture_method なし（自動で売上確定）、off_session: true
  # purpose は metadata に残し、Webhook 側で与信か決済かを見分ける
  def create_payment_intent(amount:, customer_id:, payment_method_id:,
                            order_number:, purpose:, capture_method: nil,
                            off_session: false)
    params = {
      "amount" => amount,
      "currency" => "jpy",
      "customer" => customer_id,
      "payment_method" => payment_method_id,
      "payment_method_types[0]" => "card",
      "confirm" => "true",
      "off_session" => off_session.to_s,
      "description" => "注文 #{order_number}",
      "metadata[order_number]" => order_number,
      "metadata[purpose]" => purpose
    }
    params["capture_method"] = capture_method if capture_method.present?
    post("/payment_intents", params)
  end

  # PaymentIntent を取り消す（1円与信の枠解放）
  def cancel_payment_intent(payment_intent_id)
    post("/payment_intents/#{payment_intent_id}/cancel", {})
  end

  private

  def post(path, params)
    request(Net::HTTP::Post, path, params)
  end

  def get(path, params)
    request(Net::HTTP::Get, path, params)
  end

  def request(request_class, path, params)
    raise Error.new(:not_configured, "STRIPE_SECRET_KEY が設定されていません") unless enabled?

    uri = URI.parse("#{ENDPOINT}#{path}")
    uri.query = URI.encode_www_form(params) if request_class == Net::HTTP::Get && params.any?
    http_request = request_class.new(uri)
    http_request.basic_auth(@secret_key, "")
    # Stripe API は form 形式（ネストはブラケット記法）で受け取る
    http_request.set_form_data(params) if request_class == Net::HTTP::Post
    handle_response(build_http(uri).request(http_request))
  rescue Error
    raise
  rescue Net::OpenTimeout, Net::ReadTimeout, Timeout::Error
    raise Error.new(:timeout, "Stripe API がタイムアウトしました。時間をおいて再度お試しください")
  rescue SocketError, SystemCallError, OpenSSL::SSL::SSLError => e
    raise Error.new(:network, "Stripe API に接続できませんでした（#{e.class}）")
  end

  def build_http(uri)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.open_timeout = OPEN_TIMEOUT_SECONDS
    http.read_timeout = READ_TIMEOUT_SECONDS
    http.write_timeout = WRITE_TIMEOUT_SECONDS
    http
  end

  def handle_response(response)
    body = JSON.parse(response.body.to_s)
    return body if response.code.to_i == 200

    error = body["error"] || {}
    message = error["message"].presence || "HTTP #{response.code}"
    status = response.code.to_i
    # カード拒否。与信・決済の失敗として履歴に残す
    if status == 402
      raise Error.new(:card_declined, message,
                      payment_intent_id: error.dig("payment_intent", "id"))
    end
    if [ 400, 401, 403, 404 ].include?(status)
      raise Error.new(:invalid_request,
                      "Stripe API の設定に問題があります（#{message}）。" \
                      "STRIPE_SECRET_KEY を確認してください",
                      payment_intent_id: error.dig("payment_intent", "id"))
    end

    raise Error.new(:api_error, "Stripe API でエラーが発生しました（#{message}）",
                    payment_intent_id: error.dig("payment_intent", "id"))
  rescue JSON::ParserError
    raise Error.new(:api_error, "Stripe API の応答を読み取れませんでした（HTTP #{response.code}）")
  end
end
