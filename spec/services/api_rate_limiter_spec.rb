# frozen_string_literal: true

require "rails_helper"

# 公開APIのレート制限（ApiRateLimiter）のスペック。
# Redis クライアントはフェイクに差し替え、実 Redis 無しで検証する。
RSpec.describe ApiRateLimiter do
  let(:redis) { FakeRedis.new }
  let(:limiter) { described_class.new(redis: redis) }
  let(:api_key) { "some-api-key" }
  let(:redis_key) { "api_rate_limit:#{Digest::SHA256.hexdigest(api_key)}" }

  around do |example|
    original = ENV["API_RATE_LIMIT_PER_MINUTE"]
    example.run
  ensure
    if original.nil?
      ENV.delete("API_RATE_LIMIT_PER_MINUTE")
    else
      ENV["API_RATE_LIMIT_PER_MINUTE"] = original
    end
  end

  it "increments the counter keyed by the sha256 digest of the api key" do
    limiter.check(api_key)
    limiter.check(api_key)

    expect(redis.counts[redis_key]).to eq(2)
    # 生キーを含むキーは作られない
    expect(redis.counts.keys.grep(/#{api_key}/)).to be_empty
  end

  it "sets the window expiry only on the first count" do
    limiter.check(api_key)
    expect(redis.ttls[redis_key]).to eq(60) # 仕様: ウィンドウは60秒

    redis.ttls.delete(redis_key)
    limiter.check(api_key)
    expect(redis.ttls).not_to have_key(redis_key)
  end

  it "allows requests within the limit" do
    ENV["API_RATE_LIMIT_PER_MINUTE"] = "3"

    results = Array.new(3) { limiter.check(api_key) }
    expect(results).to all(be_allowed)
  end

  it "rejects requests over the limit with retry_after from the window ttl" do
    ENV["API_RATE_LIMIT_PER_MINUTE"] = "2"

    2.times { limiter.check(api_key) }
    result = limiter.check(api_key)

    expect(result).not_to be_allowed
    expect(result.retry_after).to eq(60) # 仕様: ウィンドウは60秒
  end

  it "counts each api key independently" do
    ENV["API_RATE_LIMIT_PER_MINUTE"] = "1"

    expect(limiter.check(api_key)).to be_allowed
    expect(limiter.check(api_key)).not_to be_allowed
    expect(limiter.check("another-key")).to be_allowed
  end

  it "uses the default limit when the env is not set" do
    ENV.delete("API_RATE_LIMIT_PER_MINUTE")

    expect(described_class.limit_per_minute).to eq(300) # 仕様: 既定上限は毎分300件
  end

  it "falls back to the default limit when the env is invalid" do
    ENV["API_RATE_LIMIT_PER_MINUTE"] = "0"
    expect(described_class.limit_per_minute).to eq(300) # 仕様: 既定上限は毎分300件

    ENV["API_RATE_LIMIT_PER_MINUTE"] = "abc"
    expect(described_class.limit_per_minute).to eq(300) # 仕様: 既定上限は毎分300件
  end

  it "accepts an explicit limit and key prefix for other uses" do
    # AIアシスタント（IPアドレスごと・毎分10回）との共用
    results = Array.new(3) do
      limiter.check("192.0.2.1", limit: 2, key_prefix: "ai_assistant_rate_limit")
    end

    expect(results.map(&:allowed?)).to eq([ true, true, false ])
    expect(redis.counts.keys)
      .to eq([ "ai_assistant_rate_limit:#{Digest::SHA256.hexdigest('192.0.2.1')}" ])
  end

  it "reads the current count without incrementing (login failure counting)" do
    expect(limiter.current_count(api_key)).to eq(0)
    limiter.check(api_key)
    limiter.check(api_key)
    expect(limiter.current_count(api_key)).to eq(2)
    expect(limiter.current_count(api_key)).to eq(2)
  end

  it "current_count fails open to 0 when redis is unavailable" do
    broken_redis = instance_double(Redis)
    allow(broken_redis).to receive(:get)
      .and_raise(Redis::CannotConnectError, "Error connecting to Redis")
    broken = described_class.new(redis: broken_redis)

    expect(broken.current_count(api_key)).to eq(0)
  end

  it "fails open when redis is unavailable" do
    broken_redis = instance_double(Redis)
    allow(broken_redis).to receive(:incr)
      .and_raise(Redis::CannotConnectError, "Error connecting to Redis")
    broken = described_class.new(redis: broken_redis)

    expect(broken.check(api_key)).to be_allowed
  end
end
