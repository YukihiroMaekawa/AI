# frozen_string_literal: true

# 欠品シミュレーションの実行結果を永続化する。
# - shortage_simulation_runs: 実行単位（バッチ履歴と1対1、判定件数のサマリー付き）
# - shortage_simulation_results: 注文ごとの判定結果。
#   注文は後から編集・削除され得るため、注文番号・配送予定日は
#   スナップショットとして残し、注文への参照は削除時に nil 化する。
#   不足明細は表示専用のため jsonb で持つ。
class CreateShortageSimulations < ActiveRecord::Migration[8.1]
  def change
    create_table :shortage_simulation_runs do |t|
      t.references :batch_run, null: false, foreign_key: true, index: { unique: true }
      t.string :trigger, null: false
      t.integer :orders_count, default: 0, null: false
      t.integer :allocatable_count, default: 0, null: false
      t.integer :inbound_covered_count, default: 0, null: false
      t.integer :shortage_count, default: 0, null: false
      t.datetime :executed_at, null: false

      t.timestamps
    end

    create_table :shortage_simulation_results do |t|
      t.references :shortage_simulation_run, null: false, foreign_key: true
      t.references :order, foreign_key: { on_delete: :nullify }
      t.string :order_number, null: false
      t.date :delivery_date, null: false
      t.string :status, null: false
      t.date :available_date
      t.boolean :in_time
      t.jsonb :shortages, default: [], null: false

      t.timestamps
      t.index :status
    end
  end
end
