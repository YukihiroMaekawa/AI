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

  it "sets the window expiry on the first count and does not extend it later" do
    limiter.check(api_key)
    expect(redis.ttls[redis_key]).to eq(60) # 仕様: ウィンドウは60秒

    redis.ttls[redis_key] = 30
    limiter.check(api_key)
    expect(redis.ttls[redis_key]).to eq(30)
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
    allow(broken_redis).to receive(:eval)
      .and_raise(Redis::CannotConnectError, "Error connecting to Redis")
    broken = described_class.new(redis: broken_redis)

    expect(broken.check(api_key)).to be_allowed
  end

  it "repairs a counter key that has no expiry instead of limiting forever" do
    # 旧実装で INCR と EXPIRE の間に落ちたキーの再現（TTL 無し）
    redis.counts[redis_key] = 5

    limiter.check(api_key)

    expect(redis.ttls[redis_key]).to eq(60)
  end

  it "reserves multiple identifiers atomically and consumes none when one is at the limit" do
    entries = [ { identifier: "ip:192.0.2.1:admin@example.com", limit: 2 },
                { identifier: "ip:192.0.2.1", limit: 3 } ]

    expect(limiter.reserve(entries)).to be_allowed
    expect(limiter.reserve(entries)).to be_allowed
    # メール単位が上限に達したら、IP単位も消費しない
    expect(limiter.reserve(entries)).not_to be_allowed
    expect(limiter.current_count("ip:192.0.2.1:admin@example.com")).to eq(2)
    expect(limiter.current_count("ip:192.0.2.1")).to eq(2)

    # 別メールアドレスなら IP 単位の残り枠を使える
    other = [ { identifier: "ip:192.0.2.1:other@example.com", limit: 2 },
              { identifier: "ip:192.0.2.1", limit: 3 } ]
    expect(limiter.reserve(other)).to be_allowed
    expect(limiter.reserve(other)).not_to be_allowed
  end

  it "allows exactly the limit under concurrent reservations" do
    entries = [ { identifier: "concurrent@example.com", limit: 10 } ]
    ready = Queue.new
    go = Queue.new
    threads = Array.new(20) do
      Thread.new do
        ready << true
        go.pop
        limiter.reserve(entries).allowed?
      end
    end
    20.times { ready.pop }
    20.times { go << true }

    expect(threads.map(&:value).count(true)).to eq(10)
    expect(limiter.current_count("concurrent@example.com")).to eq(10)
  end

  it "release returns one reservation without going below zero" do
    limiter.check(api_key)
    limiter.check(api_key)

    expect(limiter.release(api_key)).to be(true)
    expect(limiter.current_count(api_key)).to eq(1)
    limiter.release(api_key)
    limiter.release(api_key)
    expect(limiter.current_count(api_key)).to eq(0)
    expect(redis.counts).not_to have_key(redis_key)
  end

  it "reset clears the counter" do
    limiter.check(api_key)
    limiter.check(api_key)

    expect(limiter.reset(api_key)).to be(true)
    expect(limiter.current_count(api_key)).to eq(0)
  end

  it "reserve, release and reset fail open when redis is unavailable" do
    broken_redis = instance_double(Redis)
    allow(broken_redis).to receive(:eval)
      .and_raise(Redis::CannotConnectError, "Error connecting to Redis")
    allow(broken_redis).to receive(:del)
      .and_raise(Redis::CannotConnectError, "Error connecting to Redis")
    broken = described_class.new(redis: broken_redis)

    expect(broken.reserve([ { identifier: api_key, limit: 1 } ])).to be_allowed
    expect(broken.release(api_key)).to be(false)
    expect(broken.reset(api_key)).to be(false)
  end

  it "builds the shared redis client with an explicit timeout" do
    described_class.instance_variable_set(:@redis, nil)
    allow(Redis).to receive(:new).and_return(redis)

    expect(described_class.redis).to eq(redis)
    expect(Redis).to have_received(:new)
      .with(hash_including(timeout: described_class::REDIS_TIMEOUT_SECONDS))
  ensure
    described_class.instance_variable_set(:@redis, nil)
  end
end
