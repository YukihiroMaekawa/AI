# frozen_string_literal: true

# ロケーションに「出荷口からの近さ」を表す優先順位を追加する。
# 小さいほど出荷口に近い。既存ロケーションは既定値100（未設定相当）で、
# ABC分析の移動提案は倉庫内の中央値と比較するため、全件同値なら提案は出ない。
class AddPriorityToLocations < ActiveRecord::Migration[8.1]
  def change
    add_column :locations, :priority, :integer, null: false, default: 100
  end
end
