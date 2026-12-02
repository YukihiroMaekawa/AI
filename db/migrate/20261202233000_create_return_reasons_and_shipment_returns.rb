# frozen_string_literal: true

# 返品理由マスターと返品履歴。
# 返品は記録のみの機能で、在庫・ステータスには一切触れない。
# 理由の初期データは廃棄理由と同じ方式でマイグレーションでも投入する。
class CreateReturnReasonsAndShipmentReturns < ActiveRecord::Migration[8.1]
  def up
    create_table :return_reasons do |t|
      t.string :code, null: false
      t.string :name, null: false

      t.timestamps
    end
    add_index :return_reasons, :code, unique: true

    execute <<~SQL
      INSERT INTO return_reasons (code, name, created_at, updated_at)
      VALUES ('defective', '不良品', NOW(), NOW()),
             ('wrong_delivery', '誤配送', NOW(), NOW()),
             ('transit_damage', '配送破損', NOW(), NOW()),
             ('customer', '顧客都合', NOW(), NOW())
    SQL

    create_table :shipment_returns do |t|
      t.references :shipment_box, null: false, foreign_key: true, index: { unique: true }
      t.references :return_reason, null: false, foreign_key: true

      t.timestamps
    end
  end

  def down
    drop_table :shipment_returns
    drop_table :return_reasons
  end
end
