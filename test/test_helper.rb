ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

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
