# frozen_string_literal: true

# 欠品シミュレーションの実行単位。実行基盤は BatchRun（バッチ履歴）に
# 乗り、判定結果と件数サマリーはここに残す。
class ShortageSimulationRun < ApplicationRecord
  include AuditLoggable

  TRIGGERS = {
    "auto" => "自動実行",
    "manual" => "手動実行"
  }.freeze

  belongs_to :batch_run
  has_many :results, class_name: "ShortageSimulationResult",
                     dependent: :destroy, inverse_of: :shortage_simulation_run

  validates :trigger, presence: true, inclusion: { in: TRIGGERS.keys }
  validates :executed_at, presence: true

  scope :recent, -> { order(executed_at: :desc, id: :desc) }

  def trigger_label
    TRIGGERS[trigger]
  end
end
