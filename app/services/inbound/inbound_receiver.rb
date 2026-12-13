# frozen_string_literal: true

# 入庫確定・入庫取消の入口。入庫予定（ヘッダー）単位で全明細を
# 一括処理する（部分入庫はしない）。
# 実装は配下の実行クラス（.call）に分ける:
# - 入庫確定: Receive、入庫取消: Cancel
class Inbound::InboundReceiver
  class InvalidStatus < StandardError; end
  class ShelfNotSpecified < StandardError; end
  class ShelfOutOfWarehouse < StandardError; end

  # 取り消せない明細がある場合に raise する。reasons に明細ごとの理由を持つ
  class CancellationBlocked < StandardError
    attr_reader :reasons

    def initialize(reasons)
      @reasons = reasons
      super(reasons.join("／"))
    end
  end

  def initialize(schedule)
    @schedule = schedule
  end

  # 入庫確定。実装は Receive
  def receive!(shelf_ids, expiry_dates = {})
    Receive.new(@schedule).call(shelf_ids, expiry_dates)
  end

  # 入庫取消。実装は Cancel
  def cancel!
    Cancel.new(@schedule).call
  end
end
