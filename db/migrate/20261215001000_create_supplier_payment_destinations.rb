# frozen_string_literal: true

# 仕入先の支払い先を「通貨＋アドレス」のリストへ移す。
# ネットワークはアドレス形式から判定して内部にだけ持ち、画面には出さない。
# 既存の3アドレスは支払い先へ移行し（EthereumはUSDT/USDCの2行）、
# 旧カラムは削除する。
class CreateSupplierPaymentDestinations < ActiveRecord::Migration[8.1]
  def up
    create_table :supplier_payment_destinations do |t|
      t.references :supplier, null: false, foreign_key: true
      t.string :currency, null: false
      t.string :address, null: false
      t.string :network, null: false

      t.timestamps
    end
    add_index :supplier_payment_destinations, %i[supplier_id currency address],
              unique: true, name: "index_payment_destinations_on_supplier_currency_address"

    execute <<~SQL
      INSERT INTO supplier_payment_destinations
        (supplier_id, currency, address, network, created_at, updated_at)
      SELECT id, 'USDT', usdt_payment_address, 'tron', NOW(), NOW()
        FROM suppliers WHERE usdt_payment_address IS NOT NULL AND usdt_payment_address <> ''
      UNION ALL
      SELECT id, 'USDC', solana_payment_address, 'solana', NOW(), NOW()
        FROM suppliers WHERE solana_payment_address IS NOT NULL AND solana_payment_address <> ''
      UNION ALL
      SELECT id, 'USDT', ethereum_payment_address, 'ethereum', NOW(), NOW()
        FROM suppliers WHERE ethereum_payment_address IS NOT NULL AND ethereum_payment_address <> ''
      UNION ALL
      SELECT id, 'USDC', ethereum_payment_address, 'ethereum', NOW(), NOW()
        FROM suppliers WHERE ethereum_payment_address IS NOT NULL AND ethereum_payment_address <> ''
    SQL

    remove_column :suppliers, :usdt_payment_address
    remove_column :suppliers, :solana_payment_address
    remove_column :suppliers, :ethereum_payment_address
  end

  def down
    add_column :suppliers, :usdt_payment_address, :string
    add_column :suppliers, :solana_payment_address, :string
    add_column :suppliers, :ethereum_payment_address, :string

    execute <<~SQL
      UPDATE suppliers SET usdt_payment_address = d.address
        FROM supplier_payment_destinations d
       WHERE d.supplier_id = suppliers.id AND d.network = 'tron' AND d.currency = 'USDT'
    SQL
    execute <<~SQL
      UPDATE suppliers SET solana_payment_address = d.address
        FROM supplier_payment_destinations d
       WHERE d.supplier_id = suppliers.id AND d.network = 'solana' AND d.currency = 'USDC'
    SQL
    execute <<~SQL
      UPDATE suppliers SET ethereum_payment_address = d.address
        FROM supplier_payment_destinations d
       WHERE d.supplier_id = suppliers.id AND d.network = 'ethereum'
    SQL

    drop_table :supplier_payment_destinations
  end
end
