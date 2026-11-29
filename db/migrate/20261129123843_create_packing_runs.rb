# frozen_string_literal: true

# 箱割り番号（PackingRun）の追加。箱割り1回の実行 = 1レコードで、
# その実行でできた箱（shipment_boxes）が全て同じ run に属する。
# 既存の箱には注文ごとに1つの run を作って紐付ける。
class CreatePackingRuns < ActiveRecord::Migration[8.1]
  class MigrationShipmentBox < ApplicationRecord
    self.table_name = "shipment_boxes"
  end

  class MigrationPackingRun < ApplicationRecord
    self.table_name = "packing_runs"
  end

  def up
    create_table :packing_runs do |t|
      t.datetime :exported_at
      t.timestamps
    end

    add_reference :shipment_boxes, :packing_run, foreign_key: true

    MigrationShipmentBox.distinct.pluck(:order_id).each do |order_id|
      run = MigrationPackingRun.create!
      MigrationShipmentBox.where(order_id: order_id).update_all(packing_run_id: run.id)
    end

    change_column_null :shipment_boxes, :packing_run_id, false
  end

  def down
    remove_reference :shipment_boxes, :packing_run, foreign_key: true
    drop_table :packing_runs
  end
end
