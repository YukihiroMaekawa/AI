# frozen_string_literal: true

# 商品マスター再設計。
# 商品はコード・名称・企画だけを持ち、販売金額と税率は商品特性、
# カテゴリ・重量・梱包・配送・容積率・在庫下限・既定仕入先・
# クーポンフラグ・取扱属性はSKU単位の商品戸籍へ移す。
# 在庫・入庫・発注・注文・クーポン紐付け・売上・在庫集計は
# 商品特性（販売用商品CD／SKU）単位へ切り替える。
# 既存データは代表特性（商品ごとの最小IDの特性）へ寄せる。
class RedesignProductMaster < ActiveRecord::Migration[8.1]
  OPERATIONAL_TABLES = %w[stocks order_lines inbound_schedule_lines purchase_order_lines].freeze

  def up
    ensure_variants_and_registries
    add_variant_and_registry_attributes
    copy_product_attributes_to_variants
    move_operational_references
    move_sales_references
    move_product_images
    remove_product_attributes
  end

  def down
    restore_product_attributes
    restore_sales_references
    restore_operational_references
    restore_product_images
    remove_variant_and_registry_attributes
  end

  private

  # 代表特性が無い商品と、戸籍が無い特性を補う
  def ensure_variants_and_registries
    execute <<~SQL
      INSERT INTO product_variants
        (product_id, sales_code, sku, price, created_at, updated_at)
      SELECT products.id, products.code, products.code, products.price,
             CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM products
      WHERE NOT EXISTS (
        SELECT 1 FROM product_variants
        WHERE product_variants.product_id = products.id
      )
    SQL
    execute <<~SQL
      INSERT INTO product_registries
        (product_variant_id, hazardous, fragile, created_at, updated_at)
      SELECT product_variants.id, FALSE, FALSE,
             CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM product_variants
      WHERE NOT EXISTS (
        SELECT 1 FROM product_registries
        WHERE product_registries.product_variant_id = product_variants.id
      )
    SQL
  end

  def add_variant_and_registry_attributes
    add_column :product_variants, :tax_rate, :integer, default: 10, null: false
    add_check_constraint :product_variants, "tax_rate = ANY (ARRAY[8, 10])",
                         name: "product_variants_tax_rate_valid"

    add_column :product_registries, :category, :string
    add_column :product_registries, :weight_grams, :integer
    add_column :product_registries, :packing_type, :string
    add_column :product_registries, :mail_delivery, :boolean, default: false, null: false
    add_column :product_registries, :cool_delivery, :boolean, default: false, null: false
    add_column :product_registries, :volume_rate, :integer
    add_column :product_registries, :low_stock_threshold, :integer
    add_reference :product_registries, :default_supplier, foreign_key: { to_table: :suppliers }
    add_column :product_registries, :coupon, :boolean, default: false, null: false
  end

  def copy_product_attributes_to_variants
    # 代表特性の販売金額は従来の商品価格が正。税率は全特性へ写す
    execute <<~SQL
      UPDATE product_variants
      SET tax_rate = products.tax_rate,
          price = CASE
            WHEN product_variants.id = representative.id THEN products.price
            ELSE product_variants.price
          END
      FROM products
      JOIN LATERAL (
        SELECT id FROM product_variants AS variants
        WHERE variants.product_id = products.id
        ORDER BY variants.id LIMIT 1
      ) AS representative ON TRUE
      WHERE product_variants.product_id = products.id
    SQL
    execute <<~SQL
      UPDATE product_registries
      SET category = products.category,
          weight_grams = products.weight_grams,
          packing_type = products.packing_type,
          mail_delivery = products.mail_delivery,
          cool_delivery = products.cool_delivery,
          volume_rate = products.volume_rate,
          low_stock_threshold = products.low_stock_threshold,
          default_supplier_id = products.default_supplier_id,
          coupon = products.coupon
      FROM product_variants
      JOIN products ON products.id = product_variants.product_id
      WHERE product_registries.product_variant_id = product_variants.id
    SQL

    change_column_null :product_registries, :category, false
    change_column_null :product_registries, :weight_grams, false
    change_column_null :product_registries, :packing_type, false
    add_check_constraint :product_registries, "weight_grams > 0",
                         name: "product_registries_weight_grams_positive"
    add_check_constraint :product_registries, "NOT (mail_delivery AND cool_delivery)",
                         name: "product_registries_delivery_flags_exclusive"
    add_check_constraint :product_registries, "volume_rate >= 1 AND volume_rate <= 100",
                         name: "product_registries_volume_rate_range"
    add_check_constraint :product_registries, "low_stock_threshold >= 0",
                         name: "product_registries_low_stock_threshold_non_negative"
  end

  def move_operational_references
    rename_table :product_stocks, :product_variant_stocks
    rename_table :product_coupons, :product_variant_coupons
    execute "ALTER TABLE product_variant_stocks RENAME CONSTRAINT " \
            "product_stocks_quantity_non_negative TO " \
            "product_variant_stocks_quantity_non_negative"
    execute "ALTER TABLE product_variant_stocks RENAME CONSTRAINT " \
            "product_stocks_allocated_quantity_non_negative TO " \
            "product_variant_stocks_allocated_quantity_non_negative"

    (OPERATIONAL_TABLES + %w[product_variant_stocks product_variant_coupons]).each do |table|
      add_reference table, :product_variant, foreign_key: true
      fill_representative_variant(table)
      remove_column table, :product_id
      change_column_null table, :product_variant_id, false
    end

    add_index :stocks, %i[product_variant_id shelf_id expiry_date], unique: true,
              nulls_not_distinct: true,
              name: "index_stocks_on_variant_shelf_and_expiry"
    add_index :order_lines, %i[order_id product_variant_id], unique: true
    add_index :inbound_schedule_lines, %i[inbound_schedule_id product_variant_id], unique: true,
              name: "index_inbound_lines_on_schedule_and_variant"
    add_index :product_variant_stocks, %i[product_variant_id warehouse_id], unique: true,
              name: "index_product_variant_stocks_on_variant_and_warehouse"
    add_index :product_variant_coupons, %i[product_variant_id coupon_id], unique: true,
              name: "index_product_variant_coupons_on_variant_and_coupon"
  end

  def fill_representative_variant(table)
    execute <<~SQL
      UPDATE #{table}
      SET product_variant_id = (
        SELECT MIN(product_variants.id) FROM product_variants
        WHERE product_variants.product_id = #{table}.product_id
      )
    SQL
  end

  def move_sales_references
    add_reference :sales_records, :product_variant,
                  foreign_key: { on_delete: :nullify }, index: true
    add_column :sales_records, :sales_code, :string
    add_column :sales_records, :sku, :string
    add_column :sales_records, :color, :string
    add_column :sales_records, :size, :string
    execute <<~SQL
      UPDATE sales_records
      SET product_variant_id = representative.id,
          sales_code = representative.sales_code,
          sku = representative.sku,
          color = representative.color,
          size = representative.size
      FROM (
        SELECT DISTINCT ON (product_id)
               id, product_id, sales_code, sku, color, size
        FROM product_variants
        ORDER BY product_id, id
      ) AS representative
      WHERE representative.product_id = sales_records.product_id
    SQL
    # 旧データで商品が削除済みの売上も、商品コードを販売用商品CD／SKUとして残す
    execute <<~SQL
      UPDATE sales_records
      SET sales_code = product_code, sku = product_code
      WHERE sales_code IS NULL
    SQL
    change_column_null :sales_records, :sales_code, false
    change_column_null :sales_records, :sku, false
    add_index :sales_records, %i[product_variant_id sale_date]
    remove_column :sales_records, :product_id
  end

  def move_product_images
    execute <<~SQL
      UPDATE active_storage_attachments
      SET record_type = 'ProductVariant',
          record_id = representative.id
      FROM (
        SELECT DISTINCT ON (product_id) id, product_id
        FROM product_variants
        ORDER BY product_id, id
      ) AS representative
      WHERE representative.product_id = active_storage_attachments.record_id
        AND active_storage_attachments.record_type = 'Product'
        AND active_storage_attachments.name = 'image'
    SQL
  end

  def remove_product_attributes
    remove_column :products, :category
    remove_column :products, :weight_grams
    remove_column :products, :packing_type
    remove_column :products, :mail_delivery
    remove_column :products, :cool_delivery
    remove_column :products, :volume_rate
    remove_column :products, :low_stock_threshold
    remove_column :products, :default_supplier_id
    remove_column :products, :price
    remove_column :products, :tax_rate
    remove_column :products, :coupon
  end

  def restore_product_attributes
    add_column :products, :category, :string
    add_column :products, :weight_grams, :integer
    add_column :products, :packing_type, :string
    add_column :products, :mail_delivery, :boolean, default: false, null: false
    add_column :products, :cool_delivery, :boolean, default: false, null: false
    add_column :products, :volume_rate, :integer
    add_column :products, :low_stock_threshold, :integer
    add_reference :products, :default_supplier, foreign_key: { to_table: :suppliers }
    add_column :products, :price, :integer
    add_column :products, :tax_rate, :integer, default: 10, null: false
    add_column :products, :coupon, :boolean, default: false, null: false

    execute <<~SQL
      UPDATE products
      SET category = product_registries.category,
          weight_grams = product_registries.weight_grams,
          packing_type = product_registries.packing_type,
          mail_delivery = product_registries.mail_delivery,
          cool_delivery = product_registries.cool_delivery,
          volume_rate = product_registries.volume_rate,
          low_stock_threshold = product_registries.low_stock_threshold,
          default_supplier_id = product_registries.default_supplier_id,
          coupon = product_registries.coupon,
          price = product_variants.price,
          tax_rate = product_variants.tax_rate
      FROM product_variants
      JOIN product_registries
        ON product_registries.product_variant_id = product_variants.id
      WHERE product_variants.product_id = products.id
        AND product_variants.id = (
          SELECT MIN(variants.id) FROM product_variants AS variants
          WHERE variants.product_id = products.id
        )
    SQL

    change_column_null :products, :weight_grams, false
    add_check_constraint :products, "NOT (mail_delivery AND cool_delivery)",
                         name: "products_delivery_flags_exclusive"
    add_check_constraint :products, "low_stock_threshold >= 0",
                         name: "products_low_stock_threshold_non_negative"
    add_check_constraint :products, "price >= 0", name: "products_price_non_negative"
    add_check_constraint :products, "tax_rate = ANY (ARRAY[8, 10])",
                         name: "products_tax_rate_valid"
    add_check_constraint :products, "volume_rate >= 1 AND volume_rate <= 100",
                         name: "products_volume_rate_range"
    add_check_constraint :products, "weight_grams > 0",
                         name: "products_weight_grams_positive"
  end

  def restore_sales_references
    add_reference :sales_records, :product, foreign_key: { on_delete: :nullify }, index: true
    execute <<~SQL
      UPDATE sales_records
      SET product_id = product_variants.product_id
      FROM product_variants
      WHERE product_variants.id = sales_records.product_variant_id
    SQL
    add_index :sales_records, %i[product_id sale_date]
    remove_column :sales_records, :product_variant_id
    remove_column :sales_records, :sales_code
    remove_column :sales_records, :sku
    remove_column :sales_records, :color
    remove_column :sales_records, :size
  end

  def restore_operational_references
    (OPERATIONAL_TABLES + %w[product_variant_stocks product_variant_coupons]).each do |table|
      add_reference table, :product, foreign_key: true
      execute <<~SQL
        UPDATE #{table}
        SET product_id = product_variants.product_id
        FROM product_variants
        WHERE product_variants.id = #{table}.product_variant_id
      SQL
      remove_column table, :product_variant_id
      change_column_null table, :product_id, false
    end

    add_index :stocks, %i[product_id shelf_id expiry_date], unique: true,
              nulls_not_distinct: true
    add_index :order_lines, %i[order_id product_id], unique: true
    add_index :inbound_schedule_lines, %i[inbound_schedule_id product_id], unique: true,
              name: "index_inbound_schedule_lines_on_schedule_and_product"
    add_index :product_variant_stocks, %i[product_id warehouse_id], unique: true
    add_index :product_variant_coupons, %i[product_id coupon_id], unique: true

    execute "ALTER TABLE product_variant_stocks RENAME CONSTRAINT " \
            "product_variant_stocks_quantity_non_negative TO " \
            "product_stocks_quantity_non_negative"
    execute "ALTER TABLE product_variant_stocks RENAME CONSTRAINT " \
            "product_variant_stocks_allocated_quantity_non_negative TO " \
            "product_stocks_allocated_quantity_non_negative"
    rename_table :product_variant_stocks, :product_stocks
    rename_table :product_variant_coupons, :product_coupons
  end

  def restore_product_images
    execute <<~SQL
      UPDATE active_storage_attachments
      SET record_type = 'Product',
          record_id = product_variants.product_id
      FROM product_variants
      WHERE product_variants.id = active_storage_attachments.record_id
        AND active_storage_attachments.record_type = 'ProductVariant'
        AND active_storage_attachments.name = 'image'
        AND product_variants.id = (
          SELECT MIN(variants.id) FROM product_variants AS variants
          WHERE variants.product_id = product_variants.product_id
        )
    SQL
  end

  def remove_variant_and_registry_attributes
    remove_column :product_variants, :tax_rate
    remove_column :product_registries, :category
    remove_column :product_registries, :weight_grams
    remove_column :product_registries, :packing_type
    remove_column :product_registries, :mail_delivery
    remove_column :product_registries, :cool_delivery
    remove_column :product_registries, :volume_rate
    remove_column :product_registries, :low_stock_threshold
    remove_column :product_registries, :default_supplier_id
    remove_column :product_registries, :coupon
  end
end
