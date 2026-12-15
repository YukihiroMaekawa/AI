# frozen_string_literal: true

# 画面のカタログ（ロール権限の対象画面の正）。
# サイドバーのメニュー構成と対応し、権限設定画面のチェックボックス、
# サーバー側のアクセス判定、フロントのメニュー表示がすべてここを参照する。
# 新しい画面を追加したら、ここへ1行足し、CONTROLLER_SCREENS にも
# 入口コントローラを割り当てること（対応漏れはスペックで検出する）。
class ScreenCatalog
  # key: 権限キー / label: 画面名 / group: サイドバーのグループ / path: 入口パス
  # nav_label: サイドバー表示名（省略時は label）/ title: ヘッダー見出し（省略時は label）
  SCREENS = [
    { key: "dashboard", label: "ダッシュボード", group: "概要", path: "/", nav_label: "トップ" },
    { key: "warehouses", label: "倉庫マスター", group: "マスター", path: "/warehouses" },
    { key: "suppliers", label: "仕入先マスター", group: "マスター", path: "/suppliers" },
    { key: "customers", label: "顧客マスター", group: "マスター", path: "/customers" },
    { key: "product_plans", label: "商品企画", group: "マスター", path: "/product_plans" },
    { key: "products", label: "商品マスター", group: "マスター", path: "/products" },
    { key: "coupons", label: "クーポン", group: "マスター", path: "/coupons" },
    { key: "locations", label: "ロケーション", group: "マスター", path: "/locations", title: "ロケーションマスター" },
    { key: "shelves", label: "棚", group: "マスター", path: "/shelves", title: "棚マスター" },
    { key: "disposal_reasons", label: "廃棄理由", group: "マスター", path: "/disposal_reasons", title: "廃棄理由マスター" },
    { key: "return_reasons", label: "返品理由", group: "マスター", path: "/return_reasons", title: "返品理由マスター" },
    { key: "stocks", label: "在庫", group: "業務", path: "/stocks", title: "在庫管理" },
    { key: "stock_transfers", label: "在庫移動", group: "業務", path: "/stock_transfers/new" },
    { key: "purchase_orders", label: "発注", group: "業務", path: "/purchase_orders", title: "発注管理" },
    { key: "inbound_schedules", label: "入庫予定", group: "業務", path: "/inbound_schedules", title: "入庫予定管理" },
    { key: "orders", label: "注文", group: "業務", path: "/orders", title: "注文管理" },
    { key: "allocations", label: "在庫引当", group: "業務", path: "/allocations" },
    { key: "packings", label: "箱割り", group: "業務", path: "/packings" },
    { key: "slip_exports", label: "伝票出力", group: "業務", path: "/slip_exports" },
    { key: "shipments", label: "出庫登録", group: "業務", path: "/shipments" },
    { key: "shipment_returns", label: "返品履歴", group: "業務", path: "/shipment_returns" },
    { key: "inquiries", label: "問い合わせ", group: "業務", path: "/inquiries", title: "問い合わせ管理" },
    { key: "customer_mails", label: "メール通知", group: "業務", path: "/customer_mails" },
    { key: "stock_days_reports", label: "在庫日数レポート", group: "業務", path: "/stock_days_report" },
    { key: "stagnant_stock_reports", label: "滞留在庫レポート", group: "業務", path: "/stagnant_stock_report" },
    { key: "abc_reports", label: "ABC分析", group: "業務", path: "/abc_report" },
    { key: "sales_reports", label: "売上管理", group: "業務", path: "/sales_report" },
    { key: "point_reports", label: "ポイントレポート", group: "業務", path: "/point_report" },
    { key: "shortage_simulations", label: "欠品シミュレーション", group: "業務", path: "/shortage_simulations" },
    { key: "batch_runs", label: "バッチ管理", group: "業務", path: "/batch_runs" },
    { key: "ai_assistant", label: "AIアシスタント", group: "システム", path: "/ai_assistant" },
    { key: "webhooks", label: "Webhook", group: "システム", path: "/webhooks", title: "Webhook管理" },
    { key: "audit_logs", label: "監査ログ", group: "システム", path: "/audit_logs" },
    { key: "users", label: "ユーザー管理", group: "システム", path: "/users" },
    { key: "roles", label: "ロール権限", group: "システム", path: "/roles" }
  ].freeze

  KEYS = SCREENS.map { |screen| screen[:key] }.freeze

  # 入口コントローラ → 画面キー。画面に付随する入口（CSV取り込み・
  # 検品・伝票表示など）は、その画面の権限で判定する。
  CONTROLLER_SCREENS = {
    "home" => "dashboard",
    "warehouses" => "warehouses",
    "suppliers" => "suppliers",
    "supplier_payment_destinations" => "suppliers",
    "customers" => "customers",
    "customer_point_adjustments" => "customers",
    "product_plans" => "product_plans",
    "products" => "products",
    "coupons" => "coupons",
    "locations" => "locations",
    "shelves" => "shelves",
    "shelf_qr_labels" => "shelves",
    "disposal_reasons" => "disposal_reasons",
    "return_reasons" => "return_reasons",
    "stocks" => "stocks",
    "stock_exports" => "stocks",
    "stock_disposals" => "stocks",
    "stock_transfers" => "stock_transfers",
    "purchase_orders" => "purchase_orders",
    "inbound_schedules" => "inbound_schedules",
    "inbound_imports" => "inbound_schedules",
    "inbound_schedule_exports" => "inbound_schedules",
    "inbound_receivings" => "inbound_schedules",
    "orders" => "orders",
    "order_point_previews" => "orders",
    "order_imports" => "orders",
    "order_exports" => "orders",
    "allocations" => "allocations",
    "allocation_list" => "allocations",
    "packing_list" => "packings",
    "slip_exports" => "slip_exports",
    "picking_lists" => "slip_exports",
    "shipments" => "shipments",
    "delivery_slips" => "shipments",
    "inspections" => "shipments",
    "shipment_returns" => "shipment_returns",
    "inquiries" => "inquiries",
    "inquiry_messages" => "inquiries",
    "customer_mails" => "customer_mails",
    "stock_days_reports" => "stock_days_reports",
    "stagnant_stock_reports" => "stagnant_stock_reports",
    "abc_reports" => "abc_reports",
    "sales_reports" => "sales_reports",
    "point_reports" => "point_reports",
    "shortage_simulations" => "shortage_simulations",
    "batch_runs" => "batch_runs",
    "ai_assistant" => "ai_assistant",
    "webhooks" => "webhooks",
    "webhook_deliveries" => "webhooks",
    "audit_logs" => "audit_logs",
    "users" => "users",
    "roles" => "roles"
  }.freeze

  def self.keys
    KEYS
  end

  def self.key?(key)
    KEYS.include?(key)
  end

  def self.label_for(key)
    SCREENS.find { |screen| screen[:key] == key }&.fetch(:label)
  end

  # コントローラに対応する画面キー（対応が無い入口は nil＝判定で拒否する）
  def self.screen_key_for_controller(controller_path)
    CONTROLLER_SCREENS[controller_path]
  end

  # サイドバーメニュー用: アクセスできる画面だけをグループごとに返す。
  # メニュー構成（グループ・表示名・見出し・入口パス）の正はここで、
  # フロントはアイコン対応と描画だけを持つ。
  def self.menu_for(keys)
    allowed = SCREENS.select { |screen| keys.include?(screen[:key]) }
    allowed.group_by { |screen| screen[:group] }.map do |group, screens|
      { group: group,
        items: screens.map do |screen|
          { screen: screen[:key], label: screen[:nav_label] || screen[:label],
            title: screen[:title] || screen[:label], href: screen[:path] }
        end }
    end
  end

  # 権限設定画面用: グループごとに画面をまとめる（表示順は定義順）
  def self.grouped
    SCREENS.group_by { |screen| screen[:group] }.map do |group, screens|
      { group: group, screens: screens.map { |s| { key: s[:key], label: s[:label] } } }
    end
  end
end
