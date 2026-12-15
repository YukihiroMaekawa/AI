# frozen_string_literal: true

# Redis のフェイク（レート制限のスペック用）。
# リクエストを跨いでカウントが積み上がる状態の再現が必要なため、
# 検証付きダブルではなくフェイクを残す。実 Redis との契約は
# spec/services/fake_contract_spec.rb で検証する。
# 障害系（接続エラー）は検証付きダブルで再現する（フェイクは持たない）。
# 実 Redis を必須にしないため、INCR / EXPIRE / TTL / DEL と、
# ApiRateLimiter の Lua スクリプト（eval）の意味だけをメモリ上で再現する。
# eval は実 Redis では原子的に実行されるため、フェイクでも排他する。
# 期限の経過そのものは再現しない（TTL は EXPIRE で指定された秒数をそのまま返す）。
class FakeRedis
  attr_reader :counts, :ttls

  def initialize
    @counts = Hash.new(0)
    @ttls = {}
    @mutex = Mutex.new
  end

  def get(key)
    @mutex.synchronize { @counts.key?(key) ? @counts[key].to_s : nil }
  end

  def incr(key)
    @mutex.synchronize { @counts[key] += 1 }
  end

  def expire(key, seconds)
    @mutex.synchronize do
      @ttls[key] = seconds
      true
    end
  end

  def ttl(key)
    @mutex.synchronize { @ttls.fetch(key, -1) }
  end

  def del(key)
    @mutex.synchronize do
      existed = @counts.key?(key)
      @counts.delete(key)
      @ttls.delete(key)
      existed ? 1 : 0
    end
  end

  # ApiRateLimiter のスクリプトだけを再現する（汎用 Lua 実行はしない）
  def eval(script, keys:, argv:)
    @mutex.synchronize do
      case script
      when ApiRateLimiter::INCREMENT_SCRIPT then eval_increment(keys, argv)
      when ApiRateLimiter::RESERVE_SCRIPT then eval_reserve(keys, argv)
      when ApiRateLimiter::RELEASE_SCRIPT then eval_release(keys)
      else raise ArgumentError, "FakeRedis does not implement this script"
      end
    end
  end

  private

  def eval_increment(keys, argv)
    key = keys.first
    @counts[key] += 1
    @ttls[key] = argv.first.to_i if @ttls.fetch(key, -1) == -1
    [ @counts[key], @ttls[key] ]
  end

  def eval_reserve(keys, argv)
    window = argv[keys.size].to_i
    denied = keys.each_index.find { |i| @counts[keys[i]] >= argv[i].to_i }
    if denied
      key = keys[denied]
      @ttls[key] = window if @ttls.fetch(key, -1) == -1
      return [ 0, @ttls[key] ]
    end

    keys.each do |key|
      @counts[key] += 1
      @ttls[key] = window if @ttls.fetch(key, -1) == -1
    end
    [ 1, 0 ]
  end

  def eval_release(keys)
    key = keys.first
    if @counts[key] <= 1
      @counts.delete(key)
      @ttls.delete(key)
      0
    else
      @counts[key] -= 1
    end
  end
end
