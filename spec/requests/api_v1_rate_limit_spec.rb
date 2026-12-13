# frozen_string_literal: true

require "rails_helper"

# 公開APIのレート制限（Api::V1::BaseController の before_action）のリクエストスペック。
# Redis クライアントはフェイクに差し替え、実 Redis 無しで検証する。
# 仕様は docs/specs/warehouse-system/api-orders.md の「レート制限」を参照。
RSpec.describe "Api::V1 rate limit" do
  include ApiKeyAuth

  # キーごとに独立して数えることを検証するため、許可キーは2つ登録する
  def api_keys
    "#{ApiKeyAuth::API_KEY}, second-key"
  end

  let(:redis) { FakeRedis.new }

  around do |example|
    original = ENV["API_RATE_LIMIT_PER_MINUTE"]
    ENV["API_RATE_LIMIT_PER_MINUTE"] = "3"
    example.run
  ensure
    if original.nil?
      ENV.delete("API_RATE_LIMIT_PER_MINUTE")
    else
      ENV["API_RATE_LIMIT_PER_MINUTE"] = original
    end
  end

  before do
    allow(ApiRateLimiter).to receive(:redis).and_return(redis)
  end

  def request_order(headers: auth_headers)
    get api_v1_order_path("ORD-2026-001"), headers: headers, as: :json
  end

  it "allows requests within the limit" do
    3.times do
      request_order
      expect(response).not_to have_http_status(:too_many_requests)
    end
  end

  it "returns 429 with errors and Retry-After when the limit is exceeded" do
    3.times { request_order }

    request_order
    expect(response).to have_http_status(:too_many_requests)
    expect(response_json["errors"]).to eq([ "リクエスト数の上限を超えました。しばらく待ってから再試行してください" ])
    expect(response.headers["Retry-After"]).to eq("60") # 仕様: ウィンドウは60秒
  end

  it "does not count unauthenticated requests" do
    5.times do
      request_order(headers: {})
      expect(response).to have_http_status(:unauthorized)
    end

    3.times do
      request_order
      expect(response).not_to have_http_status(:too_many_requests)
    end
  end

  it "counts each api key independently" do
    3.times { request_order }
    request_order
    expect(response).to have_http_status(:too_many_requests)

    request_order(headers: auth_headers("second-key"))
    expect(response).not_to have_http_status(:too_many_requests)
  end

  it "fails open when redis is unavailable" do
    broken_redis = instance_double(Redis)
    allow(broken_redis).to receive(:incr)
      .and_raise(Redis::CannotConnectError, "Error connecting to Redis")
    allow(ApiRateLimiter).to receive(:redis).and_return(broken_redis)

    5.times do
      request_order
      expect(response).not_to have_http_status(:too_many_requests)
      expect(response).not_to have_http_status(:internal_server_error)
    end
  end
end
