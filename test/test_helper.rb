require "simplecov"
SimpleCov.start do
  cover "app/**/*.rb"
  # 分岐カバレッジ（C1）も計測する。主指標は従来どおり行カバレッジのままにする。
  enable_coverage :branch
  primary_coverage :line
end

ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "support/api_key_auth"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # SimpleCov: collect coverage per parallel worker (merged via .resultset.json)
    parallelize_setup do |worker|
      SimpleCov.command_name "#{SimpleCov.command_name}-#{worker}"
    end

    parallelize_teardown do |_worker|
      SimpleCov.result
    end

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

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
      OrderAllocator.new(order, warehouse: warehouse || warehouses(:main)).allocate!
      order.reload
    end

    # 注文を作って箱割りまで済ませた状態で返すテスト用ヘルパー。
    # inspect: true の場合は全明細を検品済みにして出庫可能な状態にする。
    def create_packed_order(order_number:, product:, quantity:, warehouse: nil, inspect: false, **attrs)
      order = create_allocated_order(order_number: order_number, product: product,
                                     quantity: quantity, warehouse: warehouse, **attrs)
      BoxPacker.new(order).pack!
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
        order_number: order_number,
        recipient_name: "テスト太郎",
        recipient_address: "東京都千代田区1-1-1",
        delivery_date: Date.new(2026, 12, 20),
        status: "pending"
      }.merge(attrs))
      order.order_lines.build(product: product, quantity: quantity)
      order.save!
      order
    end
  end
end
