# frozen_string_literal: true

# 最新の欠品シミュレーション結果の要約
class AiAssistant::Tools::ShortageSummary < AiAssistant::Tools::Base
  def self.definition
    {
      name: "shortage_summary",
      description: "最新の欠品シミュレーション結果（引当可能・入庫予定で賄える・欠品の件数と欠品注文）",
      parameters: { type: "OBJECT", properties: {} }
    }
  end

  def call
    run = ShortageSimulationRun.recent.first
    return { error: "欠品シミュレーションがまだ実行されていません" } unless run

    {
      executed_at: run.executed_at.iso8601,
      orders_count: run.orders_count,
      allocatable_count: run.allocatable_count,
      inbound_covered_count: run.inbound_covered_count,
      shortage_count: run.shortage_count,
      shortage_orders: run.results.where(status: "shortage").limit(LIMIT).map do |result|
        {
          order_number: result.order_number,
          delivery_date: result.delivery_date.iso8601,
          shortages: result.shortages
        }
      end
    }
  end
end
