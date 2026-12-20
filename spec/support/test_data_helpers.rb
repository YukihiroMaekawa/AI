# frozen_string_literal: true

# テスト用データ作成ヘルパー。
# 商品は名称のみ、販売用商品CD・SKU・販売金額は商品特性、
# カテゴリ・梱包サイズ・容積率・取扱属性は商品戸籍が持つ。
# 旧来の呼び出し（create_product / create_stocked_product の product キー）は
# 運用単位である商品特性（ProductVariant）を返す。
module TestDataHelpers
  VARIANT_ATTRS = %i[sales_code sku color size ticket_type price tax_rate image remove_image].freeze
  REGISTRY_ATTRS = %i[
    category weight_grams packing_type packaging_size mail_delivery cool_delivery fragile hazardous
    volume_rate low_stock_threshold default_supplier default_supplier_id coupon insert_item
    artist_ticket
  ].freeze

  # 商品＋商品特性＋商品戸籍を1件作り、商品特性を返す。
  # code は商品コード・販売用商品CD・SKU の既定値として使う。
  # name / product_plan は商品、price 等は特性、category 等は戸籍へ振り分ける。
  def create_product(code:, volume_rate: nil, mail: false, cool: false, **attrs)
    attrs = attrs.dup
    product_attrs = {
      code: code,
      name: attrs.delete(:name) || "商品#{code}",
      product_plan: attrs.delete(:product_plan),
      product_plan_id: attrs.delete(:product_plan_id)
    }.compact
    variant_attrs = { sales_code: code, sku: code }
    registry_attrs = {
      category: "テスト", weight_grams: 100, packing_type: "small",
      volume_rate: volume_rate, mail_delivery: mail, cool_delivery: cool
    }
    attrs.each do |key, value|
      if VARIANT_ATTRS.include?(key)
        variant_attrs[key] = value
      elsif REGISTRY_ATTRS.include?(key)
        registry_attrs[key] = value
      else
        raise ArgumentError, "create_product: 不明な属性 #{key}"
      end
    end
    product = Product.new(product_attrs)
    variant = product.product_variants.build(variant_attrs)
    variant.build_product_registry(registry_attrs)
    product.save!
    variant
  end

  def create_ticket_product(code:, ticket_type: "S席", price: 12_000,
                            ticket_issuance_method: "qr")
    suffix = SecureRandom.hex(3).upcase
    artist = Artist.create!(code: "ART-#{suffix}", name: "テストアーティスト")
    venue = Venue.create!(code: "VEN-#{suffix}", name: "テスト会場")
    tour = Tour.create!(code: "TOUR-#{suffix}", name: "テストツアー")
    now = Time.current
    sales_unit = SalesUnit.create!(
      tour: tour, code: "FC", name: "ファンクラブ", sale_method: "lottery",
      application_starts_at: now - 1.hour, application_ends_at: now + 1.hour,
      draw_at: now + 2.hours, payment_deadline_at: now + 3.days, price: price
    )
    plan = ProductPlan.create!(name: "テストツアー", sales_unit: sales_unit,
                               artist: artist, sales_type: "ticket",
                               ticket_issuance_method: ticket_issuance_method)
    product = Product.new(code: code, name: "チケット商品", product_plan: plan, venue: venue)
    variant = product.product_variants.build(sales_code: "#{code}-SALE", sku: "#{code}-SKU",
                                             ticket_type: ticket_type, price: price)
    registry_attributes = if ticket_issuance_method == "paper"
                            { artist_ticket: false, category: "チケット",
                              weight_grams: 1, packing_type: "small",
                              packaging_size: 80, volume_rate: 1 }
    else
                            { artist_ticket: true }
    end
    variant.build_product_registry(registry_attributes)
    product.save!
    variant
  end

  # 商品コード・販売用商品CD・SKU が全て異なる商品を作る。
  # 既定の create_product は3コード同値のため、注文（販売用商品CD単位）と
  # 在庫・入庫・発注（SKU単位）の解決を取り違えても検出できない。
  # 単位の取り違えを固定したいテストはこちらを使う。
  def create_product_with_distinct_codes(code: "0001", sales_code: nil, sku: nil, **attrs)
    create_product(code: code, sales_code: sales_code || "#{code}-1",
                   sku: sku || "SKU-#{code}", **attrs)
  end

  def create_truck_purchase_forecast_shortage(warehouse:, today: Date.current, status: "maintenance")
    suffix = SecureRandom.hex(3).upcase
    area = Area.create!(
      name: "購入予測エリア#{suffix}",
      area_components_attributes: [ { prefecture: "東京都", municipality: "千代田区" } ]
    )
    WarehouseArea.create!(warehouse: warehouse, area: area)
    variant = create_product(code: "TRUCK-FLEET-#{suffix}", packaging_size: 100, volume_rate: 100)
    order = create_order_with_line(
      order_number: "ORD-TRUCK-FLEET-#{suffix}",
      product: variant,
      quantity: 28,
      warehouse: warehouse,
      recipient_address: "東京都千代田区1-1-1"
    )
    line = order.order_lines.first
    SalesRecord.create!(
      sale_date: today - 1,
      kind: "sale",
      customer: customers(:cus_one),
      order: order,
      order_line: line,
      product_variant: variant,
      order_number: order.order_number,
      product_code: variant.product.code,
      product_name: variant.product.name,
      sales_code: variant.sales_code,
      sku: variant.sku,
      quantity: 28,
      unit_price: 100,
      tax_rate: 10,
      amount_excluding_tax: 2800,
      tax_amount: 280,
      amount_including_tax: 3080
    )
    truck = Truck.create!(
      vehicle_number: "FLEET-#{suffix}",
      registration_number: "品川 500 あ 1234",
      vehicle_type: "2t",
      capacity: 200,
      warehouse: warehouse,
      status: status,
      inspection_due_on: today + 1.year
    )
    { area:, variant:, order:, truck: }
  end

  # Product / ProductVariant のどちらを渡されても運用単位の特性へ寄せる
  def product_variant_of(record)
    return record if record.is_a?(ProductVariant)

    record.product_variants.first
  end

  # 在庫まで含めたマスター一式（倉庫→ロケーション→棚→商品特性→在庫）。
  # warehouse / shelf / product を渡した場合は新規作成せずそれを使う。
  def create_stocked_product(code:, quantity:, allocated_quantity: 0,
                             warehouse: nil, shelf: nil, product: nil, **product_attrs)
    shelf ||= begin
      suffix = SecureRandom.hex(3).upcase
      warehouse ||= Warehouse.create!(code: "WH-#{suffix}", name: "テスト倉庫#{suffix}")
      location = Location.create!(warehouse: warehouse, code: "L-#{suffix}", name: "テストロケ#{suffix}")
      Shelf.create!(location: location, code: "S-#{suffix}", name: "テスト棚")
    end
    variant = product ? product_variant_of(product) : create_product(code: code, **product_attrs)
    stock = Stock.create!(product_variant: variant, shelf: shelf,
                          quantity: quantity, allocated_quantity: allocated_quantity)
    { warehouse: shelf.location.warehouse, location: shelf.location,
      shelf: shelf, product: variant, product_variant: variant, stock: stock }
  end

  # 注文を作って引当まで済ませた状態で返す。
  def create_allocated_order(order_number:, product:, quantity:, warehouse: nil, **attrs)
    order = create_order_with_line(order_number: order_number, product: product,
                                   quantity: quantity, **attrs)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouse || warehouses(:main)).call
    order.reload
  end

  # 注文を作って箱割りまで済ませた状態で返す。
  # inspect: true の場合は全明細を検品済みにして出庫可能な状態にする。
  def create_packed_order(order_number:, product:, quantity:, warehouse: nil, inspect: false, **attrs)
    order = create_allocated_order(order_number: order_number, product: product,
                                   quantity: quantity, warehouse: warehouse, **attrs)
    Shipping::BoxPacker.new(order).call
    order.allocations.update_all(inspected_at: Time.current) if inspect
    order.reload
  end

  def create_stock_placement_proposal_stock
    warehouse = warehouses(:main)
    suffix = SecureRandom.hex(3).upcase
    near_location = Location.create!(warehouse: warehouse, code: "NEAR-#{suffix}",
                                     name: "出荷口近く", priority: 10)
    near_shelf = Shelf.create!(location: near_location, code: "001", name: "近い棚")
    far_location = Location.create!(warehouse: warehouse, code: "FAR-#{suffix}",
                                    name: "出荷口遠く", priority: 90)
    far_shelf = Shelf.create!(location: far_location, code: "001", name: "遠い棚")
    data = create_stocked_product(code: "PLACE-#{suffix}", quantity: 30,
                                  warehouse: warehouse, shelf: far_shelf)
    order = create_packed_order(order_number: "ORD-PLACE-#{suffix}",
                                product: data[:product], quantity: 4,
                                warehouse: warehouse, inspect: true)
    Shipping::BoxShipper.new(order.shipment_boxes.first).call
    data[:stock].update!(quantity: 10, allocated_quantity: 2)
    [ data[:stock], near_shelf ]
  end

  # Webhook の購読先を作る。
  def create_webhook(events, name: "テスト連携先")
    Webhook.create!(name: name, url: "https://example.com/hook", events: events)
  end

  # ブロック実行中に発行された SQL クエリ数を数える（N+1 再発検出用）。
  def count_sql_queries
    count = 0
    counter = lambda do |event|
      count += 1 unless %w[SCHEMA TRANSACTION].include?(event.payload[:name].to_s)
    end
    ActiveRecord::Base.connection.clear_query_cache
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    count
  end

  # 注文（ヘッダー＋明細1行）を作る。明細は販売用商品CD単位（商品特性）。
  def create_order_with_line(order_number:, product:, quantity:, **attrs)
    order = Order.new({ payment_method: "credit_card",
      customer: customers(:cus_one),
      order_number: order_number,
      recipient_name: "テスト太郎",
      recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.current + 7,
      status: "pending"
    }.merge(attrs))
    order.order_lines.build(product_variant: product_variant_of(product), quantity: quantity)
    order.save!
    order
  end

  # ロットを持つSKUを作る。戻り値は [product_variant, stocks]。
  def create_product_with_lots(lots)
    location = Location.create!(warehouse: warehouses(:main),
                                code: "LOT-#{SecureRandom.hex(2).upcase}", name: "ロットテストロケ")
    variant = create_product(code: "SKU-LOT-#{SecureRandom.hex(2).upcase}", name: "ロットテスト商品")
    stocks = lots.each_with_index.map do |lot, index|
      shelf = Shelf.create!(location: location, code: format("%03d", index + 1), name: "棚#{index + 1}")
      stock = Stock.create!(product_variant: variant, shelf: shelf, quantity: lot[:quantity],
                            expiry_date: lot[:expiry_date])
      stock.update!(allocated_quantity: lot[:allocated_quantity]) if lot[:allocated_quantity]
      stock.update!(expired_quantity: lot[:expired_quantity]) if lot[:expired_quantity]
      stock
    end
    [ variant, stocks ]
  end

  # 注文（ヘッダー＋複数明細）を作る。lines は [[product_variant, quantity], ...]。
  def create_order_with_lines(lines:, order_number: nil, **attrs)
    order = Order.new({ payment_method: "credit_card",
      customer: customers(:cus_one),
      order_number: order_number || "ORD-#{SecureRandom.hex(3).upcase}",
      recipient_name: "テスト太郎",
      recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.current + 7,
      status: "pending"
    }.merge(attrs))
    lines.each do |product, quantity|
      order.order_lines.build(product_variant: product_variant_of(product), quantity: quantity)
    end
    order.save!
    order
  end

  # 複数明細の注文を作って引当まで済ませた状態で返す。
  def create_allocated_order_with_lines(order_number:, lines:, warehouse: nil, **attrs)
    order = create_order_with_lines(order_number: order_number, lines: lines, **attrs)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouse || warehouses(:main)).call
    order.reload
  end

  # 入庫予定の明細行をSKU（商品特性）で引く。
  def line_of(schedule, product)
    schedule.inbound_schedule_lines.find_by!(product_variant: product_variant_of(product))
  end
end
