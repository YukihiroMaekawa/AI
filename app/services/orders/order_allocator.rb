# frozen_string_literal: true

# 注文に対する在庫引当（注文明細ごと）。
# FEFO（賞味期限の早い順 → 同期限ならロケーションコード・棚コードの若い順、
# 期限なしは最後尾）に、引当可能数（在庫数 − 引当済み数 − 期限切れ数）から按分する。
# 全明細が引当可能なときだけ引当する（部分引当はしない）。
# 引当では在庫数を減らさず、引当明細（allocations）を作る。在庫の減算は出庫処理で行う。
# ここはプラン計算（読み取り）と入口を持ち、実行は配下の
# Allocate（引当）／Release（取消）の .call に分ける。
class Orders::OrderAllocator
  class InsufficientStock < StandardError
    attr_reader :required, :available

    def initialize(required:, available:)
      @required = required
      @available = available
      super("在庫が不足しています（必要数: #{required}、引当可能数: #{available}）")
    end
  end

  class InvalidStatus < StandardError; end
  class WarehouseRequired < StandardError; end

  # warehouse: 引当対象の倉庫（省略時は注文に設定済みの倉庫）。
  # 1注文の引当は単一倉庫内のみで、倉庫を跨いだ引当はしない。
  def initialize(order, warehouse: nil)
    @order = order
    @warehouse = warehouse || order.warehouse
  end

  attr_reader :warehouse

  # 明細1件の引当予定内訳（保存はしない）。
  # [{ stock:, stock_quantity:, allocated_quantity:, available_quantity:, take: }, ...]
  def plan_for(line)
    return [] if @warehouse.nil?

    remaining = line.quantity
    candidate_stocks(line).map do |stock|
      take = [ stock.allocatable_quantity, remaining ].min
      remaining -= take
      plan_row(stock, take)
    end
  end

  # 全明細のプラン: [{ line:, rows:, total_available:, sufficient: }, ...]
  def plans
    @order.order_lines.map do |line|
      rows = plan_for(line)
      available = rows.sum { |row| row[:stock].allocatable_quantity }
      { line: line, rows: rows, total_available: available, sufficient: available >= line.quantity }
    end
  end

  def sufficient?
    plans.all? { |plan| plan[:sufficient] }
  end

  # 引当実行。実装は Allocate
  def allocate!
    Allocate.new(self, @order).call
  end

  # 引当取消。実装は Release
  def release!
    Release.new(@order).call
  end

  private

  # 引当候補の在庫（対象倉庫内、FEFO順）
  def candidate_stocks(line)
    line.product.stocks
        .includes(shelf: :location)
        .in_warehouse(@warehouse.id)
        .order(Arel.sql("stocks.expiry_date ASC NULLS LAST"), "locations.code", "shelves.code")
  end

  def plan_row(stock, take)
    {
      stock: stock,
      stock_quantity: stock.quantity,
      allocated_quantity: stock.allocated_quantity,
      available_quantity: stock.available_quantity,
      take: take
    }
  end
end
