# frozen_string_literal: true

# AIアシスタント照会チャットの読み取り専用ツール群。
# LLM に自由に SQL を書かせず、ここに定義した照会だけを
# Gemini の function calling で呼ばせる。業務操作（書き込み）は一切しない。
# 集計・判定は既存モデル・サービス（DashboardStats、StockDaysReport 等）を
# 再利用し、結果は件数上限を設けて返す。
class AiAssistantTools
  LIMIT = 20

  # Gemini へ渡す functionDeclarations。引数はすべて任意で、
  # 省略時は既定の絞り込みで答える。
  DEFINITIONS = [
    {
      name: "dashboard_summary",
      description: "倉庫全体の概況（商品数・在庫総数・ステータス別の注文件数・遅延件数など）",
      parameters: { type: "OBJECT", properties: {} }
    },
    {
      name: "search_stock",
      description: "商品コード・商品名の部分一致で在庫を照会する（在庫数・引当済み数・引当可能数・期限切れ数）",
      parameters: {
        type: "OBJECT",
        properties: {
          keyword: { type: "STRING", description: "商品コードまたは商品名の一部。省略すると全商品" }
        }
      }
    },
    {
      name: "search_orders",
      description: "注文をステータスや注文番号・配送先氏名で照会する（配送予定日の早い順）",
      parameters: {
        type: "OBJECT",
        properties: {
          status: {
            type: "STRING",
            description: "pending=未出荷, allocated=引当済, packed=箱割り済, shipped=出荷済, " \
                         "partially_returned=一部返品, fully_returned=全返品, cancelled=キャンセル"
          },
          keyword: { type: "STRING", description: "注文番号または配送先氏名の一部" }
        }
      }
    },
    {
      name: "order_detail",
      description: "注文番号を指定して注文の明細まで照会する",
      parameters: {
        type: "OBJECT",
        properties: {
          order_number: { type: "STRING", description: "注文番号" }
        },
        required: [ "order_number" ]
      }
    },
    {
      name: "low_stock_alerts",
      description: "在庫下限数を下回っている商品（低在庫アラート）の一覧",
      parameters: { type: "OBJECT", properties: {} }
    },
    {
      name: "overdue_orders",
      description: "配送予定日を過ぎても未出荷の遅延注文の一覧",
      parameters: { type: "OBJECT", properties: {} }
    },
    {
      name: "expiring_stock",
      description: "賞味期限が近いロットと期限切れロットの一覧",
      parameters: {
        type: "OBJECT",
        properties: {
          within_days: { type: "INTEGER", description: "何日以内に期限が来るロットまで含めるか（既定7日）" }
        }
      }
    },
    {
      name: "shortage_summary",
      description: "最新の欠品シミュレーション結果（引当可能・入庫予定で賄える・欠品の件数と欠品注文）",
      parameters: { type: "OBJECT", properties: {} }
    },
    {
      name: "inbound_schedules",
      description: "入庫予定の一覧（入庫予定日の早い順、遅延も含む）",
      parameters: {
        type: "OBJECT",
        properties: {
          status: { type: "STRING", description: "pending=予定, received=入庫済" }
        }
      }
    },
    {
      name: "purchase_orders",
      description: "発注の一覧（発注日の新しい順）",
      parameters: {
        type: "OBJECT",
        properties: {
          status: {
            type: "STRING",
            description: "draft=下書き, ordered=発注済, completed=完了, cancelled=キャンセル"
          }
        }
      }
    },
    {
      name: "stock_days_report",
      description: "在庫日数（引当可能数 ÷ 1日あたり出荷量）の少ない商品の一覧",
      parameters: {
        type: "OBJECT",
        properties: {
          period_days: { type: "INTEGER", description: "集計期間（30 / 90 / 180 日、既定30日）" }
        }
      }
    }
  ].freeze

  def self.definitions
    DEFINITIONS
  end

  # ツール名で照会を実行する。未知のツールや引数の不備は
  # 例外にせず error を返し、LLM が答え直せるようにする。
  def self.execute(name, args)
    args = (args || {}).transform_keys(&:to_s)
    case name
    when "dashboard_summary" then dashboard_summary
    when "search_stock" then search_stock(args["keyword"])
    when "search_orders" then search_orders(args["status"], args["keyword"])
    when "order_detail" then order_detail(args["order_number"])
    when "low_stock_alerts" then low_stock_alerts
    when "overdue_orders" then overdue_orders
    when "expiring_stock" then expiring_stock(args["within_days"])
    when "shortage_summary" then shortage_summary
    when "inbound_schedules" then inbound_schedules(args["status"])
    when "purchase_orders" then purchase_orders(args["status"])
    when "stock_days_report" then stock_days_report(args["period_days"])
    else { error: "未知のツールです: #{name}" }
    end
  end

  def self.dashboard_summary
    stats = DashboardStats.new
    {
      stats: stats.stats,
      status_breakdown: stats.status_breakdown,
      low_stock_alert_count: stats.low_stock_alerts.size,
      overdue_order_count: stats.overdue_orders.size,
      overdue_inbound_schedule_count: stats.overdue_inbound_schedules.size,
      today: Date.current.iso8601
    }
  end

  def self.search_stock(keyword)
    products = Product.ordered
    if keyword.present?
      pattern = "%#{escape_like(keyword)}%"
      products = products.where("code ILIKE :pattern OR name ILIKE :pattern", pattern: pattern)
    end
    products = products.limit(LIMIT).to_a
    totals = Stock.where(product_id: products.map(&:id)).group(:product_id).pluck(
      :product_id,
      Arel.sql("SUM(quantity)"), Arel.sql("SUM(allocated_quantity)"),
      Arel.sql("SUM(expired_quantity)")
    )
    allocatable = Stock.allocatable_totals_by_product
    {
      products: products.map do |product|
        row = totals.find { |entry| entry.first == product.id }
        {
          code: product.code, name: product.name,
          quantity: row ? row[1].to_i : 0,
          allocated_quantity: row ? row[2].to_i : 0,
          expired_quantity: row ? row[3].to_i : 0,
          allocatable_quantity: allocatable[product.id],
          low_stock_threshold: product.low_stock_threshold
        }
      end
    }
  end

  def self.search_orders(status, keyword)
    orders = Order.includes(order_lines: :product).order(:delivery_date, :id)
    orders = orders.where(status: status) if Order::STATUSES.key?(status)
    if keyword.present?
      pattern = "%#{escape_like(keyword)}%"
      orders = orders.where(
        "order_number ILIKE :pattern OR recipient_name ILIKE :pattern", pattern: pattern
      )
    end
    { orders: orders.limit(LIMIT).map { |order| order_summary(order) } }
  end

  def self.order_detail(order_number)
    order = Order.includes(order_lines: :product, warehouse: []).find_by(order_number: order_number)
    return { error: "注文が見つかりません: #{order_number}" } unless order

    order_summary(order).merge(
      recipient_address: order.recipient_address,
      carrier: order.carrier,
      warehouse_code: order.warehouse&.code,
      overdue: order.overdue?,
      lines: order.order_lines.map do |line|
        { product_code: line.product.code, product_name: line.product.name, quantity: line.quantity }
      end
    )
  end

  def self.low_stock_alerts
    {
      alerts: Product.low_stock_alerts.first(LIMIT).map do |alert|
        {
          code: alert[:product].code, name: alert[:product].name,
          unallocated_quantity: alert[:unallocated_quantity],
          low_stock_threshold: alert[:product].low_stock_threshold
        }
      end
    }
  end

  def self.overdue_orders
    {
      orders: Order.overdue.limit(LIMIT).map do |order|
        order_summary(order).merge(days_overdue: order.days_overdue)
      end
    }
  end

  def self.expiring_stock(within_days)
    days = within_days.to_i
    days = 7 unless days.positive?
    stocks = Stock.includes(:product, shelf: { location: :warehouse })
                  .where.not(expiry_date: nil)
                  .where(expiry_date: ..(Date.current + days))
                  .where("quantity > 0")
                  .order(:expiry_date, :id)
                  .limit(LIMIT)
    {
      within_days: days,
      lots: stocks.map do |stock|
        {
          product_code: stock.product.code, product_name: stock.product.name,
          lot_number: stock.lot_number, expiry_date: stock.expiry_date.iso8601,
          quantity: stock.quantity, expired_quantity: stock.expired_quantity,
          warehouse_code: stock.shelf.location.warehouse.code,
          shelf_code: stock.shelf.code,
          expired: stock.expired?
        }
      end
    }
  end

  def self.shortage_summary
    run = ShortageSimulationRun.recent.first
    return { error: "欠品シミュレーションがまだ実行されていません" } unless run

    {
      executed_at: run.executed_at.iso8601,
      orders_count: run.orders_count,
      allocatable_count: run.allocatable_count,
      inbound_covered_count: run.inbound_covered_count,
      shortage_count: run.shortage_count,
      shortage_orders: run.results.where(status: "shortage").limit(LIMIT).map do |result|
        {
          order_number: result.order_number,
          delivery_date: result.delivery_date.iso8601,
          shortages: result.shortages
        }
      end
    }
  end

  def self.inbound_schedules(status)
    schedules = InboundSchedule.includes(:supplier, :warehouse, inbound_schedule_lines: :product)
                               .order(:scheduled_date, :id)
    schedules = schedules.where(status: status) if InboundSchedule::STATUSES.key?(status)
    {
      inbound_schedules: schedules.limit(LIMIT).map do |schedule|
        {
          schedule_number: schedule.schedule_number,
          supplier_name: schedule.supplier.name,
          warehouse_code: schedule.warehouse.code,
          scheduled_date: schedule.scheduled_date.iso8601,
          status_label: schedule.status_label,
          overdue: schedule.overdue?,
          lines: schedule.inbound_schedule_lines.map do |line|
            { product_code: line.product.code, quantity: line.quantity }
          end
        }
      end
    }
  end

  def self.purchase_orders(status)
    orders = PurchaseOrder.includes(:supplier, :warehouse).order(order_date: :desc, id: :desc)
    orders = orders.where(status: status) if PurchaseOrder::STATUSES.key?(status)
    {
      purchase_orders: orders.limit(LIMIT).map do |order|
        {
          order_number: order.order_number,
          supplier_name: order.supplier.name,
          warehouse_code: order.warehouse.code,
          order_date: order.order_date.iso8601,
          desired_delivery_date: order.desired_delivery_date.iso8601,
          status_label: order.status_label,
          total_amount: order.total_amount
        }
      end
    }
  end

  def self.stock_days_report(period_days)
    report = StockDaysReport.new(period_days: period_days)
    {
      period_days: report.period_days,
      rows: report.rows.first(LIMIT).map do |row|
        {
          code: row.product.code, name: row.product.name,
          allocatable_quantity: row.allocatable_quantity,
          stock_days: row.stock_days&.round(1),
          warning_label: row.warning_label
        }
      end
    }
  end

  def self.order_summary(order)
    {
      order_number: order.order_number,
      recipient_name: order.recipient_name,
      delivery_date: order.delivery_date&.iso8601,
      status_label: order.status_label,
      lines: order.order_lines.map do |line|
        { product_code: line.product.code, quantity: line.quantity }
      end
    }
  end
  private_class_method :order_summary

  def self.escape_like(keyword)
    keyword.to_s.gsub(/[\\%_]/) { |char| "\\#{char}" }
  end
  private_class_method :escape_like
end
