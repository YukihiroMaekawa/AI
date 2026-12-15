# frozen_string_literal: true

# AIアシスタント照会チャットのツール群のレジストリ。
# LLM に自由に SQL を書かせず、ここに登録した照会だけを
# Gemini の function calling で呼ばせる。業務操作は ProposeOperation の
# 「提案」だけで、実行はユーザーの確認後に OperationExecutor が行う。
# 各ツールの定義・照会・整形は AiAssistant::Tools 配下のクラスが持ち、
# 集計・判定は既存モデル・サービス（Reports::DashboardStats、Reports::StockDaysReport 等）を
# 再利用する。ツールを増やすときはクラスを追加して TOOLS と
# SCREEN_KEYS（対応する画面権限）に登録する。
# 画面権限の無いツールの照会は AI 経由でもさせない（画面の権限判定を
# 迂回させない）。権限のないツールは Gemini へ渡さず、実行も拒否する。
class AiAssistant::Tools
  TOOLS = [
    DashboardSummary,
    SearchStock,
    SearchOrders,
    OrderDetail,
    LowStockAlerts,
    OverdueOrders,
    ExpiringStock,
    ShortageSummary,
    InboundSchedules,
    PurchaseOrders,
    StockDaysReport,
    StagnantStock,
    AbcAnalysis,
    RecentReturns,
    BatchRuns,
    StockDisposals,
    Inquiries,
    RecentShipments,
    WebhookDeliveries,
    Customers,
    CustomerRanks,
    CustomerMails,
    SalesSummary,
    Coupons,
    ManualSearch,
    ProposeOperation
  ].freeze

  # ツール → 対応する画面キー（ScreenCatalog）。この画面の権限が
  # 無いユーザーにはツールを渡さず、実行もしない。
  # propose_operation は操作の種類で画面が変わるため、引当・箱割りの
  # どちらかの権限があれば渡し、種類ごとの判定は OperationValidator が行う。
  SCREEN_KEYS = {
    DashboardSummary => %w[dashboard],
    SearchStock => %w[stocks],
    SearchOrders => %w[orders],
    OrderDetail => %w[orders],
    LowStockAlerts => %w[stocks],
    OverdueOrders => %w[orders],
    ExpiringStock => %w[stocks],
    ShortageSummary => %w[shortage_simulations],
    InboundSchedules => %w[inbound_schedules],
    PurchaseOrders => %w[purchase_orders],
    StockDaysReport => %w[stock_days_reports],
    StagnantStock => %w[stagnant_stock_reports],
    AbcAnalysis => %w[abc_reports],
    RecentReturns => %w[shipment_returns],
    BatchRuns => %w[batch_runs],
    StockDisposals => %w[stocks],
    Inquiries => %w[inquiries],
    RecentShipments => %w[shipments],
    WebhookDeliveries => %w[webhooks],
    Customers => %w[customers],
    CustomerRanks => %w[customers],
    CustomerMails => %w[customer_mails],
    SalesSummary => %w[sales_reports],
    Coupons => %w[coupons],
    ManualSearch => %w[ai_assistant],
    ProposeOperation => %w[allocations packings]
  }.freeze

  # ユーザーが使えるツールだけを返す（対応表に無いツールは渡さない）
  def self.available_tools(user)
    return [] unless user

    TOOLS.select do |klass|
      keys = SCREEN_KEYS[klass]
      keys&.any? { |key| user.can_access?(key) }
    end
  end

  # Gemini へ渡す functionDeclarations。引数はすべて任意で、
  # 省略時は既定の絞り込みで答える。
  def self.definitions(user)
    available_tools(user).map(&:definition)
  end

  # ツール名で照会を実行する。未知のツール・権限のないツール・
  # 引数の不備は例外にせず error を返し、LLM が答え直せるようにする。
  def self.execute(name, args, user:)
    tool = TOOLS.find { |klass| klass.definition[:name] == name }
    return { error: "未知のツールです: #{name}" } unless tool
    unless available_tools(user).include?(tool)
      return { error: "この照会はあなたの権限では利用できません" }
    end

    tool.new((args || {}).transform_keys(&:to_s), user: user).call
  end
end
