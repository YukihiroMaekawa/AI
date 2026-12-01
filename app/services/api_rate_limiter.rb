# frozen_string_literal: true

# 公開APIのレート制限（APIキーごとの固定ウィンドウ方式）。
# カウントは Redis に置き、Redis のキーは APIキーの SHA256 ダイジェストで
# 作る（生キーを Redis に残さない。認証側のダイジェスト比較と合わせる）。
# Redis 障害時は制限をスキップしてリクエストを通す（fail-open）。
# レート制限で API 全体を止めないためで、例外は握りつぶしてログに残す。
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
    def check(api_key)
      new.check(api_key)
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

  # APIキー（生値）を受け取り、カウントを進めたうえで判定を返す。
  # 固定ウィンドウ: 初回カウント時に 60 秒の期限を付け、期限切れでリセットされる
  def check(api_key)
    key = "#{KEY_PREFIX}:#{Digest::SHA256.hexdigest(api_key.to_s)}"
    count = redis.incr(key)
    redis.expire(key, WINDOW_SECONDS) if count == 1
    return Result.new(allowed: true) if count <= self.class.limit_per_minute

    Result.new(allowed: false, retry_after: retry_after(key))
  rescue => e
    Rails.logger.warn("APIレート制限をスキップしました（Redis障害）: #{e.class}: #{e.message}")
    Result.new(allowed: true)
  end

  private

  # ウィンドウの残り秒数。期限が取れない異常時はウィンドウ全体を返す
  def retry_after(key)
    ttl = redis.ttl(key)
    ttl.positive? ? ttl : WINDOW_SECONDS
  end

  def redis
    @redis || self.class.redis
  end
end
