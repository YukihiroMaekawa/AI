# frozen_string_literal: true

# 在庫の廃棄履歴（どの在庫を・どの理由で・いくつ・いつ廃棄したか）
class CreateStockDisposals < ActiveRecord::Migration[8.1]
  def change
    create_table :stock_disposals do |t|
      t.references :stock, null: false, foreign_key: true
      t.references :disposal_reason, null: false, foreign_key: true
      t.integer :quantity, null: false

      t.timestamps
    end
  end
end
