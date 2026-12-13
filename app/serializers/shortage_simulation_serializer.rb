# frozen_string_literal: true

# 欠品シミュレーション画面の表示用ハッシュ組み立て。
# 実行サマリー（履歴一覧でも同じ形）と注文ごとの判定結果を整える。
class ShortageSimulationSerializer
  def self.run(run)
    {
      id: run.id,
      trigger_label: run.trigger_label,
      executed_at: run.executed_at.iso8601,
      orders_count: run.orders_count,
      allocatable_count: run.allocatable_count,
      inbound_covered_count: run.inbound_covered_count,
      shortage_count: run.shortage_count
    }
  end

  def self.result(result)
    {
      id: result.id,
      order_number: result.order_number,
      delivery_date: result.delivery_date.iso8601,
      status: result.status,
      status_label: result.status_label,
      available_date: result.available_date&.iso8601,
      in_time: result.in_time,
      shortages: result.shortages
    }
  end
end
