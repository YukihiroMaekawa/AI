# frozen_string_literal: true

# 箱（伝票）の表示用ハッシュ組み立て。出庫・伝票・検品・箱割り・
# 返品登録の各画面で共通する箱の項目（伝票番号・同梱注文番号・
# 配送種別ラベル・取扱いラベル・操作可否フラグ）をここに集約する。
# 明細行は BoxLinesSerializer、注文項目は OrderSerializer を使う。
# 各画面の形は base（共通項目）を slice / merge して組み立てる。
class ShipmentBoxSerializer
  def initialize(box)
    @box = box
  end

  # 箱の共通項目。注文を使わない画面（箱割り一覧）で箱ごとの
  # クエリ（N+1）を発生させないため、注文項目と明細を辿る項目は含めない
  def base
    {
      id: @box.id,
      slip_number: @box.slip_number,
      delivery_type_label: @box.delivery_type_label,
      total_quantity: @box.total_quantity
    }
  end

  # 出庫一覧の1行
  def summary
    order_fields = OrderSerializer.new(order).base.slice(
      :order_number, :recipient_name, :delivery_date, :carrier_label
    )
    base.merge(
      order_id: order.id,
      order_numbers_label: order_numbers_label,
      handling_badges: handling_badges,
      **order_fields,
      inspected_count: @box.inspected_allocations_count,
      total_count: @box.allocations.size,
      ready: @box.ready_to_ship?,
      # 返品済みの箱はバッジを出し、登録導線を隠す
      returned: @box.returned?,
      # 追跡リンクは出庫済み・返品済みの箱だけに出す（伝票番号で業者の問い合わせページを検索する）
      tracking_url: @box.status == "packed" ? nil : Shipping::CarrierTracking.url_for(order.effective_carrier, @box.slip_number)
    )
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
    base.slice(:slip_number, :delivery_type_label).merge(
      box_id: @box.id,
      order_id: order.id,
      order_numbers_label: order_numbers_label,
      handling_badges: handling_badges,
      **order_fields,
      lines: BoxLinesSerializer.new(@box).lines { |_item, alloc, serializer|
        {
          product_code: serializer.product_code,
          product_name: serializer.product_name,
          handling_badges: alloc.stock.product.handling_badges,
          qr_svg: QrCodeSvg.call(alloc.qr_payload, module_size: 3)
        }
      }
    )
  end

  # 検品画面
  def inspection
    lines = BoxLinesSerializer.new(@box).lines { |_item, alloc, serializer|
      {
        allocation_id: alloc.id,
        product_code: serializer.product_code,
        product_name: serializer.product_name,
        inspected: serializer.inspected
      }
    }
    order_fields = OrderSerializer.new(order).base.slice(:order_number)
    base.slice(:slip_number, :delivery_type_label).merge(
      box_id: @box.id,
      order_id: order.id,
      order_numbers_label: order_numbers_label,
      **order_fields,
      lines: lines,
      completed: lines.all? { |line| line[:inspected] }
    )
  end

  # 箱割り一覧の箱1件
  def packing_row
    base.slice(:id, :slip_number, :delivery_type_label, :total_quantity).merge(
      status_label: @box.status_label, shipped: @box.shipped?, returned: @box.returned?,
      items_count: @box.items.size,
      order_numbers: @box.order_numbers, consolidated: @box.consolidated?
    )
  end

  # 返品登録フォームの表示用情報
  def return_box
    base.slice(:id, :slip_number, :delivery_type_label, :total_quantity).merge(
      order_number: order.order_number,
      order_numbers_label: order_numbers_label,
      recipient_name: order.recipient_name,
      lines: BoxLinesSerializer.new(@box).lines { |_item, _alloc, serializer|
        { product_label: serializer.product_label }
      }
    )
  end

  private

  # まとめ出荷の箱では同梱注文の注文番号をすべて併記する
  def order_numbers_label
    @box.order_numbers.join("、")
  end

  # 危険物・割れ物を含む箱はバッジで分かるようにする
  def handling_badges
    @box.handling_badges
  end

  # 箱割り一覧（packing_row）のように注文を使わない画面で
  # 箱ごとのクエリ（N+1）を発生させないため、使うときだけ読む
  def order
    @order ||= @box.order
  end
end
