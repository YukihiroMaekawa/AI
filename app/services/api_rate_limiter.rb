# frozen_string_literal: true

# レート制限（識別子ごとの固定ウィンドウ方式）。公開API（APIキーごと）と
# AIアシスタント（IPアドレスごと、limit と key_prefix を指定）で共用する。
# カウントは Redis に置き、Redis のキーは識別子の SHA256 ダイジェストで
# 作る（生のAPIキーを Redis に残さない。認証側のダイジェスト比較と合わせる）。
# Redis 障害時は制限をスキップしてリクエストを通す（fail-open）。
# レート制限で機能全体を止めないためで、例外は握りつぶしてログに残す。
class ApiRateLimiter
  WINDOW_SECONDS = 60
  DEFAULT_LIMIT_PER_MINUTE = 300
  KEY_PREFIX = "api_rate_limit"

  # 判定結果。retry_after は超過時のみ入る（ウィンドウの残り秒数）
  Result = Struct.new(:allowed, :retry_after, keyword_init: true) do
    def allowed?
      allowed
    end
  end

  class << self
    def check(identifier, limit: limit_per_minute, key_prefix: KEY_PREFIX)
      new.check(identifier, limit: limit, key_prefix: key_prefix)
    end

    # 現在のカウント（増やさずに読む）。ログイン失敗回数のような
    # 「失敗したときだけ数える」用途で、試行前に上限到達を見るために使う
    def current_count(identifier, key_prefix: KEY_PREFIX)
      new.current_count(identifier, key_prefix: key_prefix)
    end

    # 制限値は環境変数 API_RATE_LIMIT_PER_MINUTE で変更できる。
    # 未設定・不正値（0以下）の場合は既定値を使う
    def limit_per_minute
      value = ENV.fetch("API_RATE_LIMIT_PER_MINUTE", DEFAULT_LIMIT_PER_MINUTE).to_i
      value.positive? ? value : DEFAULT_LIMIT_PER_MINUTE
    end

    # 接続はプロセス内で共有する（リクエストごとに張り直さない）
    def redis
      @redis ||= Redis.new(url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0"))
    end
  end

  # redis はテストでフェイクに差し替えるために注入できるようにする
  def initialize(redis: nil)
    @redis = redis
  end

  # 識別子（公開APIはAPIキーの生値、AIアシスタントはIPアドレス）を受け取り、
  # カウントを進めたうえで判定を返す。limit 省略時は公開APIの上限を使う。
  # 固定ウィンドウ: 初回カウント時に 60 秒の期限を付け、期限切れでリセットされる
  def check(identifier, limit: self.class.limit_per_minute, key_prefix: KEY_PREFIX)
    key = key_for(identifier, key_prefix)
    count = redis.incr(key)
    redis.expire(key, WINDOW_SECONDS) if count == 1
    return Result.new(allowed: true) if count <= limit

    Result.new(allowed: false, retry_after: retry_after(key))
  rescue => e
    Rails.logger.warn("レート制限をスキップしました（Redis障害）: #{e.class}: #{e.message}")
    Result.new(allowed: true)
  end

  # 現在のカウント。Redis 障害時は 0（fail-open。check と同じ方針）
  def current_count(identifier, key_prefix: KEY_PREFIX)
    redis.get(key_for(identifier, key_prefix)).to_i
  rescue => e
    Rails.logger.warn("レート制限の参照をスキップしました（Redis障害）: #{e.class}: #{e.message}")
    0
  end

  private

  def key_for(identifier, key_prefix)
    "#{key_prefix}:#{Digest::SHA256.hexdigest(identifier.to_s)}"
  end

  # ウィンドウの残り秒数。期限が取れない異常時はウィンドウ全体を返す
  def retry_after(key)
    ttl = redis.ttl(key)
    ttl.positive? ? ttl : WINDOW_SECONDS
  end

  def redis
    @redis || self.class.redis
  end
end
