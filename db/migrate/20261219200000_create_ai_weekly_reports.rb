# frozen_string_literal: true

class CreateAiWeeklyReports < ActiveRecord::Migration[8.1]
  def change
    create_table :ai_weekly_reports do |t|
      t.date :period_start, null: false
      t.date :period_end, null: false
      t.text :summary, null: false
      t.jsonb :metrics, default: {}, null: false
      t.string :model, null: false
      t.datetime :generated_at, null: false

      t.timestamps
    end

    add_index :ai_weekly_reports, %i[period_start period_end], unique: true
    add_check_constraint :ai_weekly_reports, "period_end >= period_start",
                         name: "ai_weekly_reports_period_order"
  end
end
