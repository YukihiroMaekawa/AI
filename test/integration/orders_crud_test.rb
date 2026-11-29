# frozen_string_literal: true

require "test_helper"

class OrdersCrudIntegrationTest < ActionDispatch::IntegrationTest
  def valid_params
    { order: {
      order_number: "ORD-2026-100",
      lines: [ { product_id: products(:one).id, quantity: 2 } ],
      recipient_name: "新規太郎", recipient_address: "東京都新宿区1-1",
      recipient_phone: "", delivery_date: "2026-12-20", status: "pending"
    } }
  end

  test "create order with valid params" do
    assert_difference [ "Order.count", "OrderLine.count" ], 1 do
      post orders_path, params: valid_params
    end
    assert_redirected_to orders_path
  end

  test "create order from flat JSON body like the Inertia form sends" do
    # Inertia の useForm は order ルートなしのフラットな JSON を送る。
    # wrap_parameters が lines を params[:order] から落とさないことの回帰テスト
    assert_difference [ "Order.count", "OrderLine.count" ], 1 do
      post orders_path, params: {
        order_number: "ORD-2026-101",
        lines: [ { product_id: products(:one).id, quantity: 2 } ],
        recipient_name: "JSON太郎", recipient_address: "東京都新宿区1-1",
        recipient_phone: "", delivery_date: "2026-12-20", status: "pending", carrier: "yamato"
      }, as: :json
    end
    assert_redirected_to orders_path
  end

  test "create order with multiple lines" do
    params = valid_params
    params[:order][:lines] = [
      { product_id: products(:one).id, quantity: 2 },
      { product_id: products(:two).id, quantity: 3 }
    ]
    assert_difference "OrderLine.count", 2 do
      post orders_path, params: params
    end
    order = Order.find_by!(order_number: "ORD-2026-100")
    assert_equal 5, order.total_quantity
  end

  test "create with duplicate order number is rejected" do
    assert_no_difference "Order.count" do
      post orders_path, params: valid_params.merge(order: valid_params[:order].merge(order_number: "ORD-2026-001"))
    end
  end

  test "create with unknown product is rejected" do
    params = valid_params
    params[:order][:lines] = [ { product_id: 999_999, quantity: 1 } ]
    assert_no_difference "Order.count" do
      post orders_path, params: params
    end
  end

  test "update changes fields and lines but not order number, and product with orders cannot be destroyed" do
    order = orders(:ord_001)
    patch order_path(order), params: { order: {
      order_number: "CHANGED",
      lines: [ { product_id: products(:two).id, quantity: 9 } ],
      recipient_name: "変更名", recipient_address: "変更住所", recipient_phone: "03-0000",
      delivery_date: "2026-12-25", status: "shipped"
    } }
    assert_redirected_to orders_path
    order.reload
    assert_equal "ORD-2026-001", order.order_number
    assert_equal 9, order.total_quantity
    assert_equal products(:two), order.order_lines.first.product
    assert_equal "shipped", order.status

    assert_no_difference "Product.count" do
      delete product_path(products(:one))
    end
  end

  test "destroy removes the order" do
    order = orders(:ord_003)
    assert_difference "Order.count", -1 do
      delete order_path(order)
    end
    assert_redirected_to orders_path
  end
end
