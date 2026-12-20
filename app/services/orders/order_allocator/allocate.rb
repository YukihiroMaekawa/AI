# frozen_string_literal: true

# 注文の引当実行。全明細が引当可能なときだけ引当する（部分引当はしない）。
# 引当では在庫数を減らさず、引当明細（allocations）を作る。
# 在庫の減算は出庫処理で行う。プラン計算は Orders::OrderAllocator が担う。
class Orders::OrderAllocator
  class Allocate
    def initialize(order, warehouse: nil)
      @order = order
      @allocator = Orders::OrderAllocator.new(order, warehouse: warehouse)
    end

    def call
      raise WarehouseRequired, "引当する倉庫を指定してください" if @allocator.warehouse.nil?

      Order.transaction do
        # 状態確認は注文行をロックしてから行う。ロック前の確認だけだと、
        # 同じ注文への同時引当（二重クリック・API再送）が両方とも
        # チェックを通って二重引当になる
        @order.lock!
        raise InvalidStatus, "未出荷の注文のみ引当できます" unless @order.pending?
        raise InvalidStatus, "在庫管理対象の商品がありません" if inventory_lines.empty?
        # 対象在庫を行ロックしてからプランを確定させる。ロックせずに読んだ値で
        # 判定・積み上げをすると、同時引当で引当済み数が実引当と食い違う
        # （過剰引当）ため、出庫（Shipping::BoxShipper）と同じ方式にする
        lock_target_stocks!
        line_plans = @allocator.plans
        ensure_sufficient!(line_plans)
        create_allocations!(line_plans)
        @order.update!(status: "allocated", warehouse: @allocator.warehouse)
        Webhooks::Dispatcher.dispatch_event("allocation.created", @order)
      end
      @order
    end

    private

    # 引当対象の在庫（注文明細の商品 × 対象倉庫）を行ロックする。
    # ロック順を id 順にそろえ、同時実行時のデッドロックを避ける
    def lock_target_stocks!
      stock_ids = Stock.where(product_variant_id: inventory_lines.map(&:product_variant_id).uniq)
                       .in_warehouse(@allocator.warehouse.id)
                       .ids
      Stock.where(id: stock_ids).order(:id).lock.load
    end

    def inventory_lines
      @order.inventory_managed_lines
    end

    # 不足している明細があれば、最初の1件分を InsufficientStock で伝える
    def ensure_sufficient!(line_plans)
      shortage = line_plans.find { |plan| !plan[:sufficient] }
      return if shortage.nil?

      raise InsufficientStock.new(required: shortage[:line].quantity,
                                  available: shortage[:total_available])
    end

    # プランどおりに引当明細を作り、在庫の引当済み数を積み上げる
    def create_allocations!(line_plans)
      line_plans.each do |plan|
        plan[:rows].each do |row|
          next if row[:take] <= 0

          stock = row[:stock]
          Allocation.create!(order_line: plan[:line], stock: stock, quantity: row[:take])
          stock.update!(allocated_quantity: stock.allocated_quantity + row[:take])
        end
      end
    end
  end
end
