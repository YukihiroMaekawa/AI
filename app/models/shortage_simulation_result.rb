# frozen_string_literal: true

# 欠品シミュレーションの注文ごとの判定結果。
# 注文番号・配送予定日は実行時点のスナップショット（注文が後から
# 編集・削除されても履歴として読めるようにする）。
class ShortageSimulationResult < ApplicationRecord
  STATUSES = {
    "allocatable" => "引当可能",
    "inbound_covered" => "入庫予定で賄える",
    "shortage" => "欠品"
  }.freeze

  belongs_to :shortage_simulation_run
  belongs_to :order, optional: true

  validates :order_number, presence: true
  validates :delivery_date, presence: true
  validates :status, presence: true, inclusion: { in: STATUSES.keys }

  # 配送予定日の早い順（シミュレーションの処理順そのまま）
  scope :in_delivery_order, -> { order(:delivery_date, :id) }

  def status_label
    STATUSES[status]
  end
end
