# frozen_string_literal: true

# E2Eテスト用の初期データ投入スクリプト。
# 実行: bin/rails runner -e test e2e/seed.rb
# 全データを消してから決まったデータを作り直し、検品用QRコードの内容を
# e2e/.seed.json に書き出す。

require "json"

Allocation.delete_all
Order.delete_all
Stock.delete_all
Shelf.delete_all
Location.delete_all
Product.delete_all

product = Product.create!(code: "E2E-001", name: "E2E商品", category: "食品", weight_grams: 500, packing_type: "small")
location = Location.create!(code: "E2EL", name: "E2E倉庫")
shelf = Shelf.create!(location: location, code: "001", name: "E2E棚")
Stock.create!(product: product, shelf: shelf, quantity: 30)

order = Order.create!(
  order_number: "E2E-ORD-001", product: product, quantity: 10,
  recipient_name: "E2E太郎", recipient_address: "東京都千代田区1-1-1",
  recipient_phone: "090-0000-0000", delivery_date: Date.new(2026, 12, 25),
  status: "pending", carrier: "yamato"
)
OrderAllocator.new(order).allocate!

payloads = order.allocations.order(:id).map(&:qr_payload)
File.write(File.expand_path(".seed.json", __dir__), JSON.generate({ order_number: order.order_number, payloads: payloads }))
puts "seeded: #{payloads.size} allocations"
