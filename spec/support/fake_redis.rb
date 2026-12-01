# frozen_string_literal: true

# Redis のフェイク（レート制限のスペック用）。
# 実 Redis を必須にしないため、INCR / EXPIRE / TTL の意味だけを
# メモリ上で再現する。期限の経過そのものは再現しない
# （TTL は EXPIRE で指定された秒数をそのまま返す）。
class FakeRedis
  attr_reader :counts, :ttls

  def initialize
    @counts = Hash.new(0)
    @ttls = {}
  end

  def incr(key)
    @counts[key] += 1
  end

  def expire(key, seconds)
    @ttls[key] = seconds
    true
  end

  def ttl(key)
    @ttls.fetch(key, -1)
  end
end

# 障害系のフェイク。全コマンドが接続エラーを投げる
class BrokenRedis
  def incr(_key)
    raise Redis::CannotConnectError, "Error connecting to Redis"
  end
end
