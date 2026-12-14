# frozen_string_literal: true

# テスト用データ作成ヘルパー（旧 test/test_helper.rb の自作ヘルパーを移植）。
# 全スペックから使えるよう rails_helper で include している。
module TestDataHelpers
  # 在庫まで含めたマスター一式（倉庫→ロケーション→棚→商品→在庫）を
  # 作るテスト用ヘルパー。戻り値は各レコードのハッシュ。
  # warehouse / shelf / product を渡した場合は新規作成せずそれを使う
  # （fixtures の棚に在庫だけ作る、既存の倉庫に棚を増やす、など）。
  # 商品の追加属性（volume_rate, mail_delivery など）はキーワードで渡せる。
  def create_stocked_product(code:, quantity:, allocated_quantity: 0,
                             warehouse: nil, shelf: nil, product: nil, **product_attrs)
    shelf ||= begin
      suffix = SecureRandom.hex(3).upcase
      warehouse ||= Warehouse.create!(code: "WH-#{suffix}", name: "テスト倉庫#{suffix}")
      location = Location.create!(warehouse: warehouse, code: "L-#{suffix}", name: "テストロケ#{suffix}")
      Shelf.create!(location: location, code: "S-#{suffix}", name: "テスト棚")
    end
    product ||= Product.create!({
      code: code, name: "商品#{code}", category: "テスト",
      weight_grams: 100, packing_type: "small"
    }.merge(product_attrs))
    stock = Stock.create!(product: product, shelf: shelf,
                          quantity: quantity, allocated_quantity: allocated_quantity)
    { warehouse: shelf.location.warehouse, location: shelf.location,
      shelf: shelf, product: product, stock: stock }
  end

  # 注文を作って引当まで済ませた状態で返すテスト用ヘルパー。
  # 倉庫は warehouses(:main) が既定（別の倉庫で引当する場合は warehouse: で渡す）。
  def create_allocated_order(order_number:, product:, quantity:, warehouse: nil, **attrs)
    order = create_order_with_line(order_number: order_number, product: product,
                                   quantity: quantity, **attrs)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouse || warehouses(:main)).call
    order.reload
  end

  # 注文を作って箱割りまで済ませた状態で返すテスト用ヘルパー。
  # inspect: true の場合は全明細を検品済みにして出庫可能な状態にする。
  def create_packed_order(order_number:, product:, quantity:, warehouse: nil, inspect: false, **attrs)
    order = create_allocated_order(order_number: order_number, product: product,
                                   quantity: quantity, warehouse: warehouse, **attrs)
    Shipping::BoxPacker.new(order).call
    order.allocations.update_all(inspected_at: Time.current) if inspect
    order.reload
  end

  # Webhook の購読先を作るテスト用ヘルパー。
  def create_webhook(events, name: "テスト連携先")
    Webhook.create!(name: name, url: "https://example.com/hook", events: events)
  end

  # ブロック実行中に発行された SQL クエリ数を数える（一覧の N+1 再発検出用）。
  # SCHEMA・トランザクション管理のクエリは数えない。統合テストではリクエスト間で
  # クエリキャッシュが残るため、実リクエスト相当になるよう先にキャッシュを空にする
  # （キャッシュ済みの発行も「コードが投げたクエリ」として数える）。
  def count_sql_queries
    count = 0
    counter = lambda do |event|
      count += 1 unless %w[SCHEMA TRANSACTION].include?(event.payload[:name].to_s)
    end
    ActiveRecord::Base.connection.clear_query_cache
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    count
  end

  # 注文（ヘッダー＋明細1行）を作るテスト用ヘルパー。
  # 明細が複数必要な場合は order.order_lines.build で追加してから使うこと。
  def create_order_with_line(order_number:, product:, quantity:, **attrs)
    order = Order.new({
      customer: customers(:cus_one),
      order_number: order_number,
      recipient_name: "テスト太郎",
      recipient_address: "東京都千代田区1-1-1",
      # 固定日付だと将来「過去」になり遅延扱いで落ちるため相対日付にする
      delivery_date: Date.current + 7,
      status: "pending"
    }.merge(attrs))
    order.order_lines.build(product: product, quantity: quantity)
    order.save!
    order
  end

  # 商品マスターを作るテスト用ヘルパー。追加属性（fragile など）は
  # キーワードで渡せる。在庫も必要な場合は create_stocked_product を使う。
  def create_product(code:, volume_rate: nil, mail: false, cool: false, **attrs)
    Product.create!({
      code: code, name: "商品#{code}", category: "テスト",
      weight_grams: 100, packing_type: "small",
      volume_rate: volume_rate, mail_delivery: mail, cool_delivery: cool
    }.merge(attrs))
  end

  # ロット（棚・賞味期限・引当済み数・期限切れ数）を持つ商品を作る
  # テスト用ヘルパー。lots は
  # [{ quantity:, expiry_date:, allocated_quantity:, expired_quantity: }]
  # の配列で、戻り値は [product, stocks]。
  def create_product_with_lots(lots)
    location = Location.create!(warehouse: warehouses(:main),
                                code: "LOT-#{SecureRandom.hex(2).upcase}", name: "ロットテストロケ")
    product = Product.create!(code: "SKU-LOT-#{SecureRandom.hex(2).upcase}", name: "ロットテスト商品",
                              category: "テスト", weight_grams: 100, packing_type: "small")
    stocks = lots.each_with_index.map do |lot, index|
      shelf = Shelf.create!(location: location, code: format("%03d", index + 1), name: "棚#{index + 1}")
      stock = Stock.create!(product: product, shelf: shelf, quantity: lot[:quantity],
                            expiry_date: lot[:expiry_date])
      stock.update!(allocated_quantity: lot[:allocated_quantity]) if lot[:allocated_quantity]
      stock.update!(expired_quantity: lot[:expired_quantity]) if lot[:expired_quantity]
      stock
    end
    [ product, stocks ]
  end

  # 注文（ヘッダー＋複数明細）を作るテスト用ヘルパー。
  # lines は [[product, quantity], ...]。注文番号は省略すると自動採番する。
  def create_order_with_lines(lines:, order_number: nil, **attrs)
    order = Order.new({
      customer: customers(:cus_one),
      order_number: order_number || "ORD-#{SecureRandom.hex(3).upcase}",
      recipient_name: "テスト太郎",
      recipient_address: "東京都千代田区1-1-1",
      # 固定日付だと将来「過去」になり遅延扱いで落ちるため相対日付にする
      delivery_date: Date.current + 7,
      status: "pending"
    }.merge(attrs))
    lines.each { |product, quantity| order.order_lines.build(product: product, quantity: quantity) }
    order.save!
    order
  end

  # 複数明細の注文を作って引当まで済ませた状態で返すテスト用ヘルパー。
  def create_allocated_order_with_lines(order_number:, lines:, warehouse: nil, **attrs)
    order = create_order_with_lines(order_number: order_number, lines: lines, **attrs)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouse || warehouses(:main)).call
    order.reload
  end

  # 入庫予定の明細行を商品で引くテスト用ヘルパー。
  def line_of(schedule, product)
    schedule.inbound_schedule_lines.find_by!(product: product)
  end
end
