# frozen_string_literal: true

# キャッシュストア障害時のフェイク。実Redisの停止状態に依存せず、
# RedisCacheStore の failsafe（読み取りはミス、書き込みは失敗として素通り）
# と同じ振る舞いをメモリ上で再現する。
class BrokenCacheStore < ActiveSupport::Cache::Store
  private

  def read_entry(_key, **_options)
    nil
  end

  def write_entry(_key, _entry, **_options)
    false
  end

  def delete_entry(_key, **_options)
    false
  end
end
