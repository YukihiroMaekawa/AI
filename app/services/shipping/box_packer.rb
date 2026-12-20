# frozen_string_literal: true

# 箱割り: 引当済み注文の引当を「箱」（伝票単位）に振り分ける。
# 詰め込み計算そのものは Shipping::BoxFiller、箱割り取消は Shipping::BoxUnpacker が担い、
# ここでは箱分けグループへの振り分け・箱の作成・伝票採番・
# ステータス遷移・Webhook通知を行う。
# ルール:
# - 配送種別ごとに分ける（通常／メール便／クール便は別伝票）。両フラグが付く商品はない前提
# - 危険物は通常品と同梱せず、危険物同士だけで箱を作る（配送種別とは別の分離軸。
#   分離の単位は packing_group が正）。割れ物は同梱ルールに影響しない（伝票表示のみ）
# - 箱の容量は Shipping::BoxCapacity::CAPACITY（容積率の合計）、詰め方は Shipping::BoxFiller が正
# - 1つの引当が複数箱に分かれることもある（箱の中身は ShipmentBoxItem が数量を持つ）
# - 箱の中ではロケ棚が混ざってよい
# - 1回の実行でできた箱は同じ箱割り番号（PackingRun）に属する
# - 同一出荷先のまとめ出荷: 複数注文を渡すと、注文は分けたまま箱だけ共通にして
#   全注文の引当をまとめて詰める。箱の order_id には代表注文（最も小さい注文ID）を
#   入れ、伝票番号も代表注文で採番する。同一判定は consolidation_key が正（SSoT）で、
#   一括箱割り（BoxPackingJob）が対象注文をグループ化して渡す。
#   個別箱割りは1注文だけを渡すため、他注文を巻き込まない
class Shipping::BoxPacker
  class InvalidStatus < StandardError; end
  class AlreadyShipped < StandardError; end

  # 箱を分ける単位（SSoT）: [配送種別, 危険物か, 梱包サイズ]。
  # 伝票番号の枝番は配送種別・危険物・梱包サイズの順に振る
  GROUP_ORDER = %w[normal mail cool].product([ false, true ]).freeze
  PACKING_GROUP_ORDER = GROUP_ORDER.flat_map do |type, hazardous|
    ProductRegistry::PACKAGING_SIZES.sort.reverse.map do |size|
      [ type, hazardous, size ]
    end
  end.freeze

  # 商品が属する箱分けグループ。危険物は通常品と同梱しないため、
  # 配送種別が同じでも危険物の有無で箱を分ける
  def self.packing_group(product_variant)
    registry = product_variant.product_registry
    [ registry.delivery_type, registry.hazardous, registry.packaging_size ]
  end

  # 同一出荷先の判定キー（SSoT）: 宛名・住所・配送予定日・配送業者・出荷元倉庫。
  # 配送業者は未指定（既定値扱い）と明示指定を同じとみなすため実効値で比べる
  def self.consolidation_key(order)
    [ order.recipient_name, order.recipient_address, order.delivery_date,
      order.effective_carrier, order.warehouse_id ]
  end

  # 注文の集まりを同一出荷先ごとにグループ化する（一括箱割り用）。
  # グループ内の注文は注文ID順に並べる（先頭が代表注文になる）
  def self.consolidation_groups(orders)
    orders.group_by { |order| consolidation_key(order) }
          .values
          .map { |group| group.sort_by(&:id) }
  end

  # order_or_orders: 個別箱割りは1注文、まとめ出荷は同一出荷先の注文の配列
  def initialize(order_or_orders)
    @orders = Array(order_or_orders).sort_by(&:id)
    @order = @orders.first # 代表注文（最も小さい注文ID）
  end

  # packing_run を渡すとその箱割り番号で箱を作る（一括箱割り用）。
  # 渡さなければ新規に採番する（個別箱割り用）。
  # 戻り値は箱割りした注文の配列（注文ID順）
  def call(packing_run: nil)
    run = nil
    Order.transaction do
      # 状態確認は注文行をロックしてから行う。ロック前の確認だけだと、
      # 同じ注文への同時箱割りが両方ともチェックを通って箱が二重にできる。
      # ロック順は注文ID順にそろえ、デッドロックを避ける
      @orders.each(&:lock!)
      unless @orders.all?(&:allocated?)
        raise InvalidStatus, "引当済みの注文のみ箱割りできます"
      end
      raise InvalidStatus, "在庫管理対象の商品がありません" if allocations.none?

      run = packing_run || PackingRun.create!
      pack_boxes(run, packed_on: Time.zone.today)
      @orders.each { |order| order.update!(status: "packed") }
      @orders.each do |order|
        Webhooks::Dispatcher.dispatch_event("packing.completed", order, packing_run: run)
      end
    end
    @orders
  end

  private

  # 箱分けグループ（配送種別×危険物×梱包サイズ）の順に箱を作る。
  # 枝番（sequence）はグループをまたいで通し番号にする。
  # まとめ出荷では全注文の引当を1つの詰め込み単位として扱う
  def pack_boxes(run, packed_on:)
    sequence = 0
    first_box = nil
    grouped = allocations.group_by { |alloc| self.class.packing_group(alloc.stock.product_variant) }
    PACKING_GROUP_ORDER.each do |(type, hazardous, packaging_size)|
      group_allocations = grouped[[ type, hazardous, packaging_size ]]
      next if group_allocations.blank?

      Shipping::BoxFiller.new(group_allocations).boxes.each do |box_items|
        sequence += 1
        box = create_box(run, type, sequence, box_items, packed_on)
        first_box ||= box
      end
    end
    Shipping::PackingInsertAssigner.new(@orders, first_box).call
  end

  # 対象注文すべての引当（ロケーション・棚の若い順）。
  # 同率時の詰め順が実行ごとに変わらないよう、注文ID・引当IDで順序を確定させる
  def allocations
    Allocation.joins(:order_line)
              .where(order_lines: { order_id: @orders.map(&:id) })
              .ordered
              .order("order_lines.order_id", "allocations.id")
  end

  def create_box(run, type, sequence, box_items, packed_on)
    box = ShipmentBox.create!(
      order: @order,
      sequence: sequence,
      delivery_type: type,
      slip_number: Shipping::SlipNumber.for_box(@order, sequence, on: packed_on),
      status: "packed",
      packing_run: run
    )
    box_items.each do |item|
      allocation = item[:allocation]
      box.items.create!(
        allocation: allocation,
        quantity: item[:quantity],
        # 返品の在庫戻しで元の棚・ロットへ戻せるよう、引当元を記録する
        source_shelf: allocation.stock.shelf,
        source_expiry_date: allocation.stock.expiry_date
      )
    end
    box
  end
end
