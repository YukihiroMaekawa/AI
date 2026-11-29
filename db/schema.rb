# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_29_112907) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "allocations", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.bigint "stock_id", null: false
    t.integer "quantity"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "inspected_at"
    t.index ["order_id", "stock_id"], name: "index_allocations_on_order_id_and_stock_id", unique: true
    t.index ["order_id"], name: "index_allocations_on_order_id"
    t.index ["stock_id"], name: "index_allocations_on_stock_id"
  end

  create_table "locations", force: :cascade do |t|
    t.string "code"
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_locations_on_code", unique: true
  end

  create_table "orders", force: :cascade do |t|
    t.string "order_number"
    t.bigint "product_id", null: false
    t.integer "quantity"
    t.string "recipient_name"
    t.text "recipient_address"
    t.string "recipient_phone"
    t.date "delivery_date"
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "carrier"
    t.string "slip_number"
    t.index ["order_number"], name: "index_orders_on_order_number", unique: true
    t.index ["product_id"], name: "index_orders_on_product_id"
    t.index ["slip_number"], name: "index_orders_on_slip_number", unique: true
  end

  create_table "product_stocks", force: :cascade do |t|
    t.bigint "product_id", null: false
    t.integer "quantity", default: 0, null: false
    t.integer "allocated_quantity", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["product_id"], name: "index_product_stocks_on_product_id", unique: true
  end

  create_table "products", force: :cascade do |t|
    t.string "code"
    t.string "name"
    t.string "category"
    t.integer "weight_grams"
    t.string "packing_type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_products_on_code", unique: true
  end

  create_table "shelves", force: :cascade do |t|
    t.bigint "location_id", null: false
    t.string "code"
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["location_id", "code"], name: "index_shelves_on_location_id_and_code", unique: true
    t.index ["location_id"], name: "index_shelves_on_location_id"
  end

  create_table "stocks", force: :cascade do |t|
    t.bigint "product_id", null: false
    t.bigint "shelf_id", null: false
    t.integer "quantity"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "allocated_quantity", default: 0, null: false
    t.index ["product_id", "shelf_id"], name: "index_stocks_on_product_id_and_shelf_id", unique: true
    t.index ["product_id"], name: "index_stocks_on_product_id"
    t.index ["shelf_id"], name: "index_stocks_on_shelf_id"
  end

  add_foreign_key "allocations", "orders"
  add_foreign_key "allocations", "stocks"
  add_foreign_key "orders", "products"
  add_foreign_key "product_stocks", "products"
  add_foreign_key "shelves", "locations"
  add_foreign_key "stocks", "products"
  add_foreign_key "stocks", "shelves"
end
