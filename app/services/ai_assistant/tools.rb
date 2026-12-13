# frozen_string_literal: true

# AIアシスタント照会チャットのツール群のレジストリ。
# LLM に自由に SQL を書かせず、ここに登録した照会だけを
# Gemini の function calling で呼ばせる。業務操作は ProposeOperation の
# 「提案」だけで、実行はユーザーの確認後に OperationExecutor が行う。
# 各ツールの定義・照会・整形は AiAssistant::Tools 配下のクラスが持ち、
# 集計・判定は既存モデル・サービス（Reports::DashboardStats、Reports::StockDaysReport 等）を
# 再利用する。ツールを増やすときはクラスを追加して TOOLS に登録する。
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

  # Gemini へ渡す functionDeclarations。引数はすべて任意で、
  # 省略時は既定の絞り込みで答える。
  def self.definitions
    TOOLS.map(&:definition)
  end

  # ツール名で照会を実行する。未知のツールや引数の不備は
  # 例外にせず error を返し、LLM が答え直せるようにする。
  def self.execute(name, args)
    tool = TOOLS.find { |klass| klass.definition[:name] == name }
    return { error: "未知のツールです: #{name}" } unless tool

    tool.new((args || {}).transform_keys(&:to_s)).call
  end
end
