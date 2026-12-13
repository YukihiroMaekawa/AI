# frozen_string_literal: true

# 入庫確定・入庫取消の名前空間とエラー定義。入庫予定（ヘッダー）単位で
# 全明細を一括処理する（部分入庫はしない）。
# 実行は配下の実行クラス（.call）を呼び出し側が直接呼ぶ:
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
end
