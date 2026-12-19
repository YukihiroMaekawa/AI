# frozen_string_literal: true

# AI異常検知の説明。サーバー側で検知した異常（決済失敗・欠品などの
# 急増）について、Gemini が書いた原因候補の説明を検知日ごとに保存する。
# 同じ種類・同じ検知日の説明は1件だけ（再生成で二重に作らない）。
class CreateAiAnomalyExplanations < ActiveRecord::Migration[8.1]
  def change
    create_table :ai_anomaly_explanations do |t|
      t.string :kind, null: false
      t.date :detected_on, null: false
      t.string :title, null: false
      t.jsonb :metrics, default: {}, null: false
      t.text :explanation, null: false
      t.string :model, null: false
      t.datetime :generated_at, null: false

      t.timestamps
    end
    add_index :ai_anomaly_explanations, %i[kind detected_on], unique: true
  end
end
