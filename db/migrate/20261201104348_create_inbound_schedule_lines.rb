class CreateInboundScheduleLines < ActiveRecord::Migration[8.1]
  def change
    create_table :inbound_schedule_lines do |t|
      t.references :inbound_schedule, null: false, foreign_key: true
      t.references :product, null: false, foreign_key: true
      t.integer :quantity, null: false
      # 入庫確定時に入庫先の棚と確定日時を記録する（入庫取消のため）。確定までは NULL
      t.references :shelf, foreign_key: true
      t.datetime :received_at

      t.timestamps
    end
    add_index :inbound_schedule_lines, %i[inbound_schedule_id product_id], unique: true,
              name: "index_inbound_schedule_lines_on_schedule_and_product"
  end
end
