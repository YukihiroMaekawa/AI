# frozen_string_literal: true

# 箱割り番号（PackingRun）の表示用ハッシュ組み立て。
# 伝票出力一覧とピッキングリスト画面で共通する件数・日時を集約する。
class PackingRunSerializer
  def initialize(run)
    @run = run
  end

  # 伝票出力一覧の1行（出力可否の判定はサーバー側の結果を渡す）
  def summary
    {
      id: @run.id,
      boxes_count: @run.boxes_count,
      orders_count: @run.orders_count,
      packed_at: @run.created_at&.iso8601,
      exported: @run.exported?,
      exportable: !@run.exported?,
      exported_at: @run.exported_at&.iso8601
    }
  end

  # ピッキングリスト画面のヘッダー（合計個数は集計側の結果を受け取る）
  def picking(total_quantity)
    {
      id: @run.id,
      boxes_count: @run.boxes_count,
      orders_count: @run.orders_count,
      total_quantity: total_quantity,
      packed_at: @run.created_at&.iso8601
    }
  end
end
