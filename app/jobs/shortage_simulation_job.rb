# frozen_string_literal: true

# 欠品シミュレーションのワーカ処理。手動実行・自動実行（cron）の
# どちらも BatchRun 経由でここに来て、結果を専用テーブルへ残す。
# バッチ履歴の details には判定サマリーを1行で残す
# （注文ごとの詳細は欠品シミュレーション画面で見る）。
class ShortageSimulationJob < ApplicationJob
  include BatchJob
  queue_as :default

  # 欠品シミュレーションサービスの差し替え口（テストで委譲を検証するため）
  class_attribute :simulator_class, default: Orders::ShortageSimulator

  private

  def run_batch(batch)
    trigger = batch.input["trigger"] == "auto" ? "auto" : "manual"
    run = self.class.simulator_class.new.call(batch_run: batch, trigger: trigger)
    # 判定対象になった注文数が対象件数
    record_total_count(batch, run.orders_count)
    summary = "対象#{run.orders_count}件: 引当可能#{run.allocatable_count}件 / " \
              "入庫予定で賄える#{run.inbound_covered_count}件 / 欠品#{run.shortage_count}件"
    batch.finish!(
      success_count: run.orders_count,
      failure_count: 0,
      details: [ { "label" => "欠品シミュレーション", "ok" => true, "reason" => summary } ]
    )
  end
end
