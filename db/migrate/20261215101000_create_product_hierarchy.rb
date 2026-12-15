# frozen_string_literal: true

# 商品マスター強化: 商品企画 → 商品 → 商品特性 → 商品戸籍 の階層を追加する。
# 既存商品には代表の商品特性（SKU・販売用商品CDは商品コード、販売金額は価格）と
# 商品戸籍（危険物・割れ物は従来カラムから移行）を作り、取扱フラグの
# 保存先を商品戸籍へ移す。企画は未設定（常時販売可）のままにする。
class CreateProductHierarchy < ActiveRecord::Migration[8.1]
  def up
    create_table :product_plans do |t|
      t.string :code, null: false
      t.string :name, null: false
      t.date :sales_start_on
      t.date :sales_end_on
      t.timestamps
    end
    add_index :product_plans, :code, unique: true
    add_check_constraint :product_plans,
                         "sales_start_on IS NULL OR sales_end_on IS NULL OR sales_end_on >= sales_start_on",
                         name: "product_plans_sales_period_valid"

    add_reference :products, :product_plan, foreign_key: true

    create_table :product_variants do |t|
      t.references :product, null: false, foreign_key: { on_delete: :cascade }
      t.string :sales_code, null: false
      t.string :sku, null: false
      t.string :color
      t.string :size
      t.integer :price
      t.timestamps
    end
    add_index :product_variants, :sales_code, unique: true
    add_index :product_variants, :sku, unique: true
    add_check_constraint :product_variants, "price >= 0", name: "product_variants_price_non_negative"

    create_table :product_registries do |t|
      t.references :product_variant, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.boolean :hazardous, default: false, null: false
      t.boolean :fragile, default: false, null: false
      t.timestamps
    end

    execute <<~SQL
      INSERT INTO product_variants (product_id, sales_code, sku, price, created_at, updated_at)
      SELECT id, code, code, price, NOW(), NOW() FROM products
    SQL
    execute <<~SQL
      INSERT INTO product_registries (product_variant_id, hazardous, fragile, created_at, updated_at)
      SELECT product_variants.id, products.hazardous, products.fragile, NOW(), NOW()
      FROM product_variants JOIN products ON products.id = product_variants.product_id
    SQL

    remove_column :products, :hazardous
    remove_column :products, :fragile
  end

  def down
    add_column :products, :hazardous, :boolean, default: false, null: false
    add_column :products, :fragile, :boolean, default: false, null: false
    execute <<~SQL
      UPDATE products SET hazardous = product_registries.hazardous, fragile = product_registries.fragile
      FROM product_variants
      JOIN product_registries ON product_registries.product_variant_id = product_variants.id
      WHERE product_variants.product_id = products.id
    SQL
    drop_table :product_registries
    drop_table :product_variants
    remove_reference :products, :product_plan, foreign_key: true
    drop_table :product_plans
  end
end
