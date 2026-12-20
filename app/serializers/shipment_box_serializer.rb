# frozen_string_literal: true

# 箱（伝票）の表示用ハッシュ組み立て。出庫・伝票・検品・箱割り・
# 返品登録の各画面で共通する箱の項目（伝票番号・同梱注文番号・
# 配送種別ラベル・取扱いラベル・操作可否フラグ）をここに集約する。
# 明細行は BoxLinesSerializer、注文項目は OrderSerializer を使う。
class ShipmentBoxSerializer
  def initialize(box)
    @box = box
  end

  # 出庫一覧の1行
  def summary
    order_fields = OrderSerializer.new(order).base.slice(
      :order_number, :recipient_name, :delivery_date, :carrier_label
    )
    {
      id: @box.id,
      order_id: order.id,
      # まとめ出荷の箱では同梱注文の注文番号をすべて併記する
      order_numbers_label: @box.order_numbers.join("、"),
      slip_number: @box.slip_number,
      delivery_type_label: @box.delivery_type_label,
      # 危険物・割れ物を含む箱はバッジで分かるようにする
      handling_badges: @box.handling_badges,
      **order_fields,
      total_quantity: @box.total_quantity,
      inspected_count: @box.inspected_allocations_count,
      total_count: @box.allocations.size,
      ready: @box.ready_to_ship?,
      truck_label: @box.truck&.label,
      visit_order: @box.visit_order,
      # 返品済みの箱はバッジを出し、登録導線を隠す
      returned: @box.returned?,
      # 追跡リンクは出庫済み・返品済みの箱だけに出す（伝票番号で業者の問い合わせページを検索する）
      tracking_url: @box.packed? ? nil : Shipping::CarrierTracking.url_for(order.effective_carrier, @box.slip_number)
    }
  end

  # 出庫登録画面（明細つき）
  def detail
    lines = BoxLinesSerializer.new(@box).lines { |item, alloc, serializer|
      {
        product_label: serializer.product_label,
        stock_before: alloc.stock.quantity,
        stock_after: alloc.stock.quantity - item.quantity,
        inspected: serializer.inspected
      }
    }
    summary.merge(lines: lines)
  end

  # 配送伝票画面
  def slip
    order_fields = OrderSerializer.new(order).base.slice(
      :order_number, :carrier_label, :recipient_name, :recipient_address, :recipient_phone, :delivery_date
    )
    {
      box_id: @box.id,
      order_id: order.id,
      order_numbers_label: @box.order_numbers.join("、"),
      slip_number: @box.slip_number,
      delivery_type_label: @box.delivery_type_label,
      handling_badges: @box.handling_badges,
      **order_fields,
      lines: BoxLinesSerializer.new(@box).lines { |_item, alloc, serializer|
        {
          sku: serializer.sku,
          product_name: serializer.product_name,
          handling_badges: alloc.stock.product_variant.product_registry.handling_badges,
          qr_svg: QrCodeSvg.call(alloc.qr_payload, module_size: 3)
        }
      } + insert_lines
    }
  end

  # 検品画面
  def inspection
    lines = BoxLinesSerializer.new(@box).lines { |_item, alloc, serializer|
      {
        allocation_id: alloc.id,
        sku: serializer.sku,
        product_name: serializer.product_name,
        inspected: serializer.inspected
      }
    }
    order_fields = OrderSerializer.new(order).base.slice(:order_number)
    {
      box_id: @box.id,
      order_id: order.id,
      order_numbers_label: @box.order_numbers.join("、"),
      **order_fields,
      slip_number: @box.slip_number,
      delivery_type_label: @box.delivery_type_label,
      lines: lines,
      completed: lines.all? { |line| line[:inspected] }
    }
  end

  # 箱割り一覧の箱1件
  def packing_row
    { id: @box.id, slip_number: @box.slip_number, delivery_type_label: @box.delivery_type_label,
      status_label: @box.status_label, shipped: @box.shipped?, returned: @box.returned?,
      items_count: @box.items.size + @box.inserts.size, total_quantity: @box.total_quantity,
      order_numbers: @box.order_numbers, consolidated: @box.consolidated? }
  end

  # 返品登録フォームの表示用情報
  def return_box
    {
      id: @box.id,
      slip_number: @box.slip_number,
      order_number: order.order_number,
      order_numbers_label: @box.order_numbers.join("、"),
      delivery_type_label: @box.delivery_type_label,
      recipient_name: order.recipient_name,
      total_quantity: @box.total_quantity,
      lines: BoxLinesSerializer.new(@box).lines { |_item, _alloc, serializer|
        { product_label: serializer.product_label }
      }
    }
  end

  private

  def insert_lines
    @box.inserts.includes(product_registry: { product_variant: :product }).map do |item|
      variant = item.product_registry.product_variant
      {
        quantity: item.quantity,
        sku: variant.sku,
        product_name: variant.product_name,
        color: variant.color,
        size: variant.size,
        location_label: "同梱物",
        shelf_label: "在庫管理なし",
        insert_item: true,
        handling_badges: [],
        qr_svg: nil
      }
    end
  end

  # 箱割り一覧（packing_row）のように注文を使わない画面で
  # 箱ごとのクエリ（N+1）を発生させないため、使うときだけ読む
  def order
    @order ||= @box.order
  end
end
