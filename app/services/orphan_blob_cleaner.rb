# frozen_string_literal: true

# 孤児 Active Storage blob の掃除。
# 商品画像の検証失敗や差し替えで、どのレコードにも紐付かない blob が
# 残ることがある。アップロード直後（紐付け前）の blob を消さないよう、
# 作成から GRACE_PERIOD 以上経った未紐付け blob だけを purge する。
class OrphanBlobCleaner
  GRACE_PERIOD = 1.day

  def self.call(now: Time.current)
    new(now: now).call
  end

  def initialize(now:)
    @now = now
  end

  # 削除した blob の件数を返す
  def call
    count = 0
    orphan_blobs.find_each do |blob|
      blob.purge
      count += 1
    end
    count
  end

  private

  def orphan_blobs
    ActiveStorage::Blob
      .where.missing(:attachments)
      .where(created_at: ...(@now - GRACE_PERIOD))
  end
end
