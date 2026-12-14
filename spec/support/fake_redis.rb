# frozen_string_literal: true

# Redis のフェイク（レート制限のスペック用）。
# リクエストを跨いでカウントが積み上がる状態の再現が必要なため、
# 検証付きダブルではなくフェイクを残す。実 Redis との契約は
# spec/services/fake_contract_spec.rb で検証する。
# 障害系（接続エラー）は検証付きダブルで再現する（フェイクは持たない）。
# 実 Redis を必須にしないため、INCR / EXPIRE / TTL の意味だけを
# メモリ上で再現する。期限の経過そのものは再現しない
# （TTL は EXPIRE で指定された秒数をそのまま返す）。
class FakeRedis
  attr_reader :counts, :ttls

  def initialize
    @counts = Hash.new(0)
    @ttls = {}
  end

  def get(key)
    @counts.key?(key) ? @counts[key].to_s : nil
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
