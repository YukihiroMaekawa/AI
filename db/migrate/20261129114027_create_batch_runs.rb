class CreateBatchRuns < ActiveRecord::Migration[8.1]
  def change
    create_table :batch_runs do |t|
      t.string :kind, null: false
      t.string :status, null: false, default: "queued"
      t.integer :total_count, null: false, default: 0
      t.integer :success_count, null: false, default: 0
      t.integer :failure_count, null: false, default: 0
      t.jsonb :details, null: false, default: []
      t.jsonb :input, null: false, default: {}
      t.text :error_message
      t.text :payload
      t.datetime :started_at
      t.datetime :finished_at

      t.timestamps
    end
    add_index :batch_runs, :status
    add_index :batch_runs, :kind
  end
end
