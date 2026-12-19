# frozen_string_literal: true

# レート制限（識別子ごとの固定ウィンドウ方式）。公開API（APIキーごと）と
# AIアシスタント（ユーザーごと、limit と key_prefix を指定）で共用する。
# カウントは Redis に置き、Redis のキーは識別子の SHA256 ダイジェストで
# 作る（生のAPIキーを Redis に残さない。認証側のダイジェスト比較と合わせる）。
# Redis 障害時は制限をスキップしてリクエストを通す（fail-open）。
# レート制限で機能全体を止めないためで、例外は握りつぶしてログに残す。
class ApiRateLimiter
  WINDOW_SECONDS = 60
  DEFAULT_LIMIT_PER_MINUTE = 300
  KEY_PREFIX = "api_rate_limit"
  # Redis 障害時にリクエストを長く止めないよう、接続・読み書きの
  # タイムアウトを明示する（redis-client の既定値と同じ1秒）
  REDIS_TIMEOUT_SECONDS = 1

  # INCR と期限付けを1つの Lua スクリプトで原子的に行う。
  # 別コマンドに分けると、間で落ちたときに TTL の無いキーが残って
  # 恒久制限になる。期限の無い既存キー（旧実装の残骸）にも期限を付ける
  INCREMENT_SCRIPT = <<~LUA
    local count = redis.call('INCR', KEYS[1])
    local ttl = redis.call('TTL', KEYS[1])
    if ttl == -1 then
      redis.call('EXPIRE', KEYS[1], ARGV[1])
      ttl = tonumber(ARGV[1])
    end
    return {count, ttl}
  LUA

  # 複数キーの予約。どれか1つでも上限に達していたら、どれも増やさずに
  # 拒否する（ログインの「IP＋メール」と「IP」の二重制限で、
  # 片方だけ消費されるのを防ぐ）。ARGV は各キーの上限の後にウィンドウ秒数
  RESERVE_SCRIPT = <<~LUA
    local window = tonumber(ARGV[#KEYS + 1])
    for i = 1, #KEYS do
      local count = tonumber(redis.call('GET', KEYS[i]) or '0')
      if count >= tonumber(ARGV[i]) then
        local ttl = redis.call('TTL', KEYS[i])
        if ttl == -1 then
          redis.call('EXPIRE', KEYS[i], window)
          ttl = window
        end
        return {0, ttl}
      end
    end
    for i = 1, #KEYS do
      redis.call('INCR', KEYS[i])
      if redis.call('TTL', KEYS[i]) == -1 then
        redis.call('EXPIRE', KEYS[i], window)
      end
    end
    return {1, 0}
  LUA

  # 予約の返却。0未満にはせず、0になったらキーを消す（期限は保持する）
  RELEASE_SCRIPT = <<~LUA
    local count = tonumber(redis.call('GET', KEYS[1]) or '0')
    if count <= 1 then
      redis.call('DEL', KEYS[1])
      return 0
    end
    return redis.call('DECR', KEYS[1])
  LUA

  # 判定結果。retry_after は超過時のみ入る（ウィンドウの残り秒数）
  Result = Struct.new(:allowed, :retry_after, keyword_init: true) do
    def allowed?
      allowed
    end
  end

  class << self
    def check(identifier, limit: limit_per_minute, key_prefix: KEY_PREFIX, fail_open: true)
      new.check(identifier, limit: limit, key_prefix: key_prefix, fail_open: fail_open)
    end

    # 複数識別子の予約（entries は { identifier:, limit: } の配列）。
    # 全て上限未満のときだけ全てを加算する
    def reserve(entries, key_prefix: KEY_PREFIX)
      new.reserve(entries, key_prefix: key_prefix)
    end

    # 予約1件分の返却（成功時に数えなかったことにする）
    def release(identifier, key_prefix: KEY_PREFIX)
      new.release(identifier, key_prefix: key_prefix)
    end

    # カウントのリセット（ログイン成功時に失敗回数を消す用途）
    def reset(identifier, key_prefix: KEY_PREFIX)
      new.reset(identifier, key_prefix: key_prefix)
    end

    # 現在のカウント（増やさずに読む）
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
      @redis ||= Redis.new(url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0"),
                           timeout: REDIS_TIMEOUT_SECONDS)
    end
  end

  # redis はテストでフェイクに差し替えるために注入できるようにする
  def initialize(redis: nil)
    @redis = redis
  end

  # 識別子（公開APIはAPIキーの生値、AIアシスタントはユーザーID）を受け取り、
  # カウントを進めたうえで判定を返す。limit 省略時は公開APIの上限を使う。
  # 固定ウィンドウ: 初回カウント時に 60 秒の期限を付け、期限切れでリセットされる
  def check(identifier, limit: self.class.limit_per_minute, key_prefix: KEY_PREFIX,
            fail_open: true)
    count, ttl = redis.eval(INCREMENT_SCRIPT,
                            keys: [ key_for(identifier, key_prefix) ],
                            argv: [ WINDOW_SECONDS ])
    return Result.new(allowed: true) if count <= limit

    Result.new(allowed: false, retry_after: retry_after(ttl))
  rescue => e
    log_skip(e)
    Result.new(allowed: fail_open, retry_after: fail_open ? nil : WINDOW_SECONDS)
  end

  # 認証のような「判定と加算の間に時間のかかる処理が入る」用途の予約。
  # 先に原子的に加算しておくことで、並行試行が上限をすり抜けない。
  # 失敗として数えたくない結果（ログイン成功など）では release / reset する
  def reserve(entries, key_prefix: KEY_PREFIX)
    keys = entries.map { |entry| key_for(entry.fetch(:identifier), key_prefix) }
    argv = entries.map { |entry| entry.fetch(:limit) } + [ WINDOW_SECONDS ]
    allowed, ttl = redis.eval(RESERVE_SCRIPT, keys: keys, argv: argv)
    return Result.new(allowed: true) if allowed == 1

    Result.new(allowed: false, retry_after: retry_after(ttl))
  rescue => e
    log_skip(e)
    Result.new(allowed: true)
  end

  def release(identifier, key_prefix: KEY_PREFIX)
    redis.eval(RELEASE_SCRIPT, keys: [ key_for(identifier, key_prefix) ], argv: [])
    true
  rescue => e
    log_skip(e)
    false
  end

  def reset(identifier, key_prefix: KEY_PREFIX)
    redis.del(key_for(identifier, key_prefix))
    true
  rescue => e
    log_skip(e)
    false
  end

  # 現在のカウント。Redis 障害時は 0（fail-open。check と同じ方針）
  def current_count(identifier, key_prefix: KEY_PREFIX)
    redis.get(key_for(identifier, key_prefix)).to_i
  rescue => e
    log_skip(e)
    0
  end

  private

  def key_for(identifier, key_prefix)
    "#{key_prefix}:#{Digest::SHA256.hexdigest(identifier.to_s)}"
  end

  # ウィンドウの残り秒数。期限が取れない異常時はウィンドウ全体を返す
  def retry_after(ttl)
    ttl.to_i.positive? ? ttl.to_i : WINDOW_SECONDS
  end

  def log_skip(error)
    Rails.logger.warn("レート制限をスキップしました（Redis障害）: #{error.class}: #{error.message}")
  end

  def redis
    @redis || self.class.redis
  end
end
