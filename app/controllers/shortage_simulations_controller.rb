# frozen_string_literal: true

# 欠品シミュレーション画面。最新の実行結果（または履歴から選んだ実行）の
# 判定サマリーと注文ごとの詳細を表示し、手動実行もここから行う。
# 自動実行は GoodJob cron（ShortageSimulationScheduleJob）が担う。
class ShortageSimulationsController < ApplicationController
  HISTORY_LIMIT = 30

  def index
    history = ShortageSimulationRun.recent.limit(HISTORY_LIMIT).to_a
    run = selected_run(history)
    render inertia: "shortage_simulations/index", props: {
      run: run && ShortageSimulationSerializer.run(run),
      results: run ? run.results.in_delivery_order.map { |result| ShortageSimulationSerializer.result(result) } : [],
      history: history.map { |entry| ShortageSimulationSerializer.run(entry) },
      running: BatchRun.where(kind: "shortage_simulation", status: %w[queued processing]).exists?
    }
  end

  # 手動実行（バッチ化: バッチ履歴を作ってワーカに渡す）
  def create
    BatchStarter.call(
      kind: "shortage_simulation",
      job: ShortageSimulationJob,
      total_count: Order.pending.count,
      input: { trigger: "manual" }
    )
    redirect_to shortage_simulations_path, notice: "欠品シミュレーションを開始しました"
  end

  private

  def selected_run(history)
    return history.first if params[:run_id].blank?

    history.find { |entry| entry.id == params[:run_id].to_i } ||
      ShortageSimulationRun.find_by(id: params[:run_id])
  end
end
