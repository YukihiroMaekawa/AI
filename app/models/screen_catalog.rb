# frozen_string_literal: true

# 画面のカタログ（ロール権限の対象画面の正）。
# サイドバーのメニュー構成と対応し、権限設定画面のチェックボックス、
# サーバー側のアクセス判定、フロントのメニュー表示がすべてここを参照する。
# 権限は画面ごとに操作別（参照・追加・編集・削除）で、参照が前提になる。
# どのアクションがどの操作に当たるかもここが正（対応漏れはスペックで検出する）。
# 新しい画面を追加したら、ここへ1行足し、CONTROLLER_SCREENS にも
# 入口コントローラを割り当てること（対応漏れはスペックで検出する）。
class ScreenCatalog
  # key: 権限キー / label: 画面名 / group: サイドバーのグループ / path: 入口パス
  # nav_label: サイドバー表示名（省略時は label）/ title: ヘッダー見出し（省略時は label）
  SCREENS = [
    { key: "dashboard", label: "ダッシュボード", group: "概要", path: "/", nav_label: "トップ" },
    { key: "warehouses", label: "倉庫マスター", group: "マスター", path: "/warehouses" },
    { key: "areas", label: "エリアマスター", group: "マスター", path: "/areas" },
    { key: "trucks", label: "トラックマスター", group: "マスター", path: "/trucks" },
    { key: "vehicle_terminals", label: "車両端末マスター", group: "マスター", path: "/vehicle_terminals" },
    { key: "drivers", label: "ドライバーマスター", group: "マスター", path: "/drivers" },
    { key: "vehicle_inspection_items", label: "車両点検項目マスター", group: "マスター",
      path: "/vehicle_inspection_items" },
    { key: "admin_message_templates", label: "管理者向け定型文", group: "マスター",
      path: "/admin_message_templates" },
    { key: "driver_message_templates", label: "ドライバー向け定型文", group: "マスター",
      path: "/driver_message_templates" },
    { key: "suppliers", label: "仕入先マスター", group: "マスター", path: "/suppliers" },
    { key: "customers", label: "顧客マスター", group: "マスター", path: "/customers" },
    { key: "artists", label: "アーティストマスター", group: "マスター", path: "/artists" },
    { key: "venues", label: "会場マスター", group: "マスター", path: "/venues" },
    { key: "seats", label: "座席マスター", group: "マスター", path: "/seats" },
    { key: "tours", label: "ツアーマスター", group: "マスター", path: "/tours" },
    { key: "sales_units", label: "販売単位マスター", group: "マスター", path: "/sales_units" },
    { key: "performances", label: "公演マスター", group: "マスター", path: "/performances" },
    { key: "product_plans", label: "商品企画", group: "マスター", path: "/product_plans" },
    { key: "products", label: "商品マスター", group: "マスター", path: "/products" },
    { key: "packing_insert_settings", label: "同梱物設定", group: "マスター",
      path: "/packing_insert_settings" },
    { key: "coupons", label: "クーポン", group: "マスター", path: "/coupons" },
    { key: "locations", label: "ロケーション", group: "マスター", path: "/locations", title: "ロケーションマスター" },
    { key: "shelves", label: "棚", group: "マスター", path: "/shelves", title: "棚マスター" },
    { key: "disposal_reasons", label: "廃棄理由", group: "マスター", path: "/disposal_reasons", title: "廃棄理由マスター" },
    { key: "return_reasons", label: "返品理由", group: "マスター", path: "/return_reasons", title: "返品理由マスター" },
    { key: "stocks", label: "在庫", group: "業務", path: "/stocks", title: "在庫管理" },
    { key: "stock_transfers", label: "在庫移動", group: "業務", path: "/stock_transfers/new" },
    { key: "stock_placement_suggestions", label: "在庫配置提案", group: "業務",
      path: "/stock_placement_suggestions" },
    { key: "stock_movements", label: "在庫移動台帳", group: "業務", path: "/stock_movements" },
    { key: "stocktakings", label: "棚卸し", group: "業務", path: "/stocktakings" },
    { key: "purchase_orders", label: "発注", group: "業務", path: "/purchase_orders", title: "発注管理" },
    { key: "inbound_schedules", label: "入庫予定", group: "業務", path: "/inbound_schedules", title: "入庫予定管理" },
    { key: "orders", label: "注文", group: "業務", path: "/orders", title: "注文管理" },
    { key: "ticket_applications", label: "チケット申込・抽選", group: "業務",
      path: "/ticket_applications" },
    { key: "ticket_check_ins", label: "入場チェックイン", group: "業務",
      path: "/ticket_check_ins" },
    { key: "payment_receipts", label: "入金一覧", group: "業務", path: "/payment_receipts" },
    { key: "allocations", label: "在庫引当", group: "業務", path: "/allocations" },
    { key: "packings", label: "箱割り", group: "業務", path: "/packings" },
    { key: "slip_exports", label: "伝票出力", group: "業務", path: "/slip_exports" },
    { key: "shipments", label: "出庫登録", group: "業務", path: "/shipments" },
    { key: "shipment_returns", label: "返品履歴", group: "業務", path: "/shipment_returns" },
    { key: "customer_delivery_tracking", label: "顧客向け配送状況", group: "業務",
      path: "/customer_delivery_tracking", show_in_menu: false },
    { key: "inquiries", label: "問い合わせ", group: "業務", path: "/inquiries", title: "問い合わせ管理" },
    { key: "truck_messages", label: "トラック端末メッセージ", group: "業務",
      path: "/truck_messages" },
    { key: "truck_tracking", label: "運行管理", group: "業務", path: "/truck_tracking" },
    { key: "truck_mileages", label: "走行距離", group: "業務", path: "/truck_mileages" },
    { key: "driver_work_reports", label: "ドライバー勤務・点検", group: "業務",
      path: "/driver_work_reports" },
    { key: "customer_mails", label: "メール通知", group: "業務", path: "/customer_mails" },
    { key: "stock_days_reports", label: "在庫日数レポート", group: "業務", path: "/stock_days_report" },
    { key: "stagnant_stock_reports", label: "滞留在庫レポート", group: "業務", path: "/stagnant_stock_report" },
    { key: "abc_reports", label: "ABC分析", group: "業務", path: "/abc_report" },
    { key: "sales_reports", label: "売上管理", group: "業務", path: "/sales_report" },
    { key: "demand_forecast_reports", label: "需要予測", group: "業務", path: "/demand_forecast_report" },
    { key: "truck_fleet_forecasts", label: "トラック過不足予測", group: "業務",
      path: "/truck_fleet_forecast" },
    { key: "purchase_order_suggestions", label: "発注提案", group: "業務",
      path: "/purchase_order_suggestions" },
    { key: "shipment_reports", label: "出荷レポート", group: "業務", path: "/shipment_report" },
    { key: "supplier_payment_notices", label: "請求管理", group: "業務",
      path: "/supplier_payment_notices" },
    { key: "point_reports", label: "ポイントレポート", group: "業務", path: "/point_report" },
    { key: "point_adjustment_requests", label: "ポイント増減申請", group: "業務",
      path: "/point_adjustment_requests" },
    { key: "inquiry_reports", label: "問い合わせ分析", group: "業務", path: "/inquiry_report" },
    { key: "return_reason_reports", label: "返品理由集計", group: "業務",
      path: "/return_reason_report" },
    { key: "shortage_simulations", label: "欠品シミュレーション", group: "業務", path: "/shortage_simulations" },
    { key: "batch_runs", label: "バッチ管理", group: "業務", path: "/batch_runs" },
    { key: "ai_assistant", label: "AIアシスタント", group: "システム", path: "/ai_assistant" },
    { key: "ai_weekly_reports", label: "AI定期レポート", group: "システム",
      path: "/ai_weekly_reports" },
    { key: "ai_agent_requests", label: "AIエージェント申請", group: "システム",
      path: "/ai_agent_requests" },
    { key: "webhooks", label: "Webhook", group: "システム", path: "/webhooks", title: "Webhook管理" },
    { key: "audit_logs", label: "PostgreSQL監査ログ", group: "システム", path: "/audit_logs",
      nav_label: "監査ログ（PostgreSQL）" },
    { key: "audit_logs_dynamodb", label: "DynamoDB監査ログ", group: "システム",
      path: "/audit_logs/dynamodb" },
    { key: "audit_logs_elasticsearch", label: "Elasticsearch監査ログ", group: "システム",
      path: "/audit_logs/elasticsearch" },
    { key: "users", label: "ユーザー管理", group: "システム", path: "/users" },
    { key: "roles", label: "ロール権限", group: "システム", path: "/roles" }
  ].freeze

  KEYS = SCREENS.map { |screen| screen[:key] }.freeze

  # 操作（参照・追加・編集・削除）。参照が前提で、参照なしに
  # 追加・編集・削除だけを付けることはできない。
  OPERATIONS = [
    { key: "read", label: "参照" },
    { key: "create", label: "追加" },
    { key: "update", label: "編集" },
    { key: "destroy", label: "削除" }
  ].freeze

  OPERATION_KEYS = OPERATIONS.map { |operation| operation[:key] }.freeze

  # アクション名 → 操作の既定対応。状態遷移など既存レコードを
  # 変える操作は「編集」、新規レコードを作る操作は「追加」に寄せる。
  ACTION_OPERATIONS = {
    "index" => "read",
    "show" => "read",
    "network" => "read",
    "export" => "read",
    "pdf" => "read",
    "template" => "read",
    "preview" => "read",
    "lookup" => "read",
    "new" => "create",
    "create" => "create",
    "import_form" => "create",
    "import_csv" => "create",
    "edit" => "update",
    "update" => "update",
    "destroy" => "destroy"
  }.freeze

  # 既定対応と異なるアクション（コントローラ単位で上書きする）。
  # 引当・入庫確定・出庫のように、REST 上は create/destroy でも
  # 業務上は既存レコードの状態変更であるものは「編集」とする。
  CONTROLLER_ACTION_OPERATIONS = {
    "trucks" => { "voice_token" => "update" },
    "truck_mileages" => { "initialize_mileage" => "create", "adjust" => "create",
                          "synchronize" => "update" },
    "voice_calls" => { "incoming" => "update", "complete" => "update" },
    # AIへの質問は会話への追加、操作提案の承認・却下は編集
    "ai_assistant" => { "ask" => "create", "execute_operation" => "update",
                        "reject_operation" => "update", "explain_anomaly" => "create" },
    "ai_agent_requests" => { "approve" => "update", "reject" => "update",
                             "mark_truck_purchase_order_registered" => "update" },
    "allocation_list" => { "allocate" => "update", "bulk_allocate" => "update",
                           "release" => "update" },
    "allocations" => { "create" => "update", "destroy" => "update" },
    "customer_point_adjustments" => { "new" => "update", "create" => "update" },
    "customer_point_adjustment_requests" => { "approve" => "update", "reject" => "update" },
    "inbound_receivings" => { "create" => "update", "destroy" => "update" },
    "orders" => { "issue_tickets" => "update", "ticket_issuances" => "update" },
    "ticket_applications" => {
      "draw" => "update", "confirm_payment" => "update", "companions" => "update"
    },
    "ticket_check_ins" => { "check_in" => "update" },
    "inquiries" => { "start" => "update", "complete" => "update",
                     "mark_unhandled" => "update", "reopen" => "update" },
    # AI返信下書きの生成は発言追加と同じ「追加」扱い
    "inquiry_reply_drafts" => { "create_draft" => "create" },
    "inspections" => { "check" => "update" },
    "packing_list" => { "pack" => "update", "unpack" => "update", "bulk_pack" => "update" },
    "purchase_orders" => { "place_order" => "update", "complete" => "update",
                           "cancel" => "update" },
    "batch_runs" => { "retry_payment_import_row" => "update" },
    # 棚卸しの確定・取消は既存レコードの状態変更（実数入力は update の既定どおり編集）
    "stocktakings" => { "complete" => "update", "cancel" => "update" },
    # 支払い通知の取消は既存レコードの状態変更（発行は create の既定どおり追加）
    "supplier_payment_notices" => { "cancel" => "update" },
    "shipment_returns" => { "restock" => "update" },
    "shipments" => { "create" => "update", "bulk_ship" => "update" },
    "stock_placement_suggestions" => { "create" => "update" },
    "truck_dispatches" => { "confirm" => "update", "recalculate" => "update" },
    "truck_fleet_forecasts" => { "transfer" => "update" },
    # 伝票出力は出力済みへの状態変更を伴うため編集（CSV書き出しの参照とは別）
    "slip_exports" => { "export" => "update", "bulk_export" => "update" },
    "supplier_payment_destinations" => { "payment_test" => "update" },
    # カード登録・登録完了・Webhook受信は既存注文の決済状態の変更
    "order_card_payments" => { "create" => "update", "complete" => "update" },
    "stripe_webhooks" => { "create" => "update" },
    "users" => { "reissue_confirmation" => "update" },
    "webhook_deliveries" => { "resend" => "update" },
    "webhooks" => { "regenerate_secret" => "update" }
  }.freeze

  # 入口コントローラ → 画面キー。画面に付随する入口（CSV取り込み・
  # 検品・伝票表示など）は、その画面の権限で判定する。
  CONTROLLER_SCREENS = {
    "home" => "dashboard",
    "warehouses" => "warehouses",
    "areas" => "areas",
    "trucks" => "trucks",
    "truck_tracking" => "truck_tracking",
    "truck_mileages" => "truck_mileages",
    "voice_calls" => "trucks",
    "vehicle_terminals" => "vehicle_terminals",
    "drivers" => "drivers",
    "vehicle_inspection_items" => "vehicle_inspection_items",
    "driver_work_reports" => "driver_work_reports",
    "driver_work_sessions" => "driver_work_reports",
    "admin_message_templates" => "admin_message_templates",
    "driver_message_templates" => "driver_message_templates",
    "truck_messages" => "truck_messages",
    "suppliers" => "suppliers",
    "supplier_payment_destinations" => "suppliers",
    "customers" => "customers",
    "artists" => "artists",
    "venues" => "venues",
    "seats" => "seats",
    "tours" => "tours",
    "sales_units" => "sales_units",
    "performances" => "performances",
    "ticket_applications" => "ticket_applications",
    "customer_point_adjustments" => "customers",
    "customer_point_adjustment_requests" => "point_adjustment_requests",
    "product_plans" => "product_plans",
    "products" => "products",
    "packing_insert_settings" => "packing_insert_settings",
    "product_imports" => "products",
    "product_exports" => "products",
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
    "stock_placement_suggestions" => "stock_placement_suggestions",
    "stock_movements" => "stock_movements",
    "stocktakings" => "stocktakings",
    "purchase_orders" => "purchase_orders",
    "inbound_schedules" => "inbound_schedules",
    "inbound_imports" => "inbound_schedules",
    "inbound_schedule_exports" => "inbound_schedules",
    "inbound_receivings" => "inbound_schedules",
    "orders" => "orders",
    "ticket_check_ins" => "ticket_check_ins",
    "payment_receipts" => "payment_receipts",
    "order_card_payments" => "orders",
    "stripe_webhooks" => "orders",
    "order_point_previews" => "orders",
    "order_imports" => "orders",
    "order_exports" => "orders",
    "allocations" => "allocations",
    "allocation_list" => "allocations",
    "packing_list" => "packings",
    "slip_exports" => "slip_exports",
    "picking_lists" => "slip_exports",
    "shipments" => "shipments",
    "truck_dispatches" => "shipments",
    "delivery_slips" => "shipments",
    "inspections" => "shipments",
    "customer_delivery_tracking" => "customer_delivery_tracking",
    "shipment_returns" => "shipment_returns",
    "inquiries" => "inquiries",
    "inquiry_messages" => "inquiries",
    "inquiry_reply_drafts" => "inquiries",
    "customer_mails" => "customer_mails",
    "stock_days_reports" => "stock_days_reports",
    "stagnant_stock_reports" => "stagnant_stock_reports",
    "abc_reports" => "abc_reports",
    "sales_reports" => "sales_reports",
    "demand_forecast_reports" => "demand_forecast_reports",
    "truck_fleet_forecasts" => "truck_fleet_forecasts",
    "purchase_order_suggestions" => "purchase_order_suggestions",
    "shipment_reports" => "shipment_reports",
    "supplier_payment_notices" => "supplier_payment_notices",
    "point_reports" => "point_reports",
    "inquiry_reports" => "inquiry_reports",
    "return_reason_reports" => "return_reason_reports",
    "shortage_simulations" => "shortage_simulations",
    "batch_runs" => "batch_runs",
    "ai_assistant" => "ai_assistant",
    "ai_weekly_reports" => "ai_weekly_reports",
    "ai_agent_requests" => "ai_agent_requests",
    "webhooks" => "webhooks",
    "webhook_deliveries" => "webhooks",
    "audit_logs" => "audit_logs",
    "audit_logs/dynamodb" => "audit_logs_dynamodb",
    "audit_logs/elasticsearch" => "audit_logs_elasticsearch",
    "users" => "users",
    "roles" => "roles"
  }.freeze

  def self.keys
    KEYS
  end

  def self.key?(key)
    KEYS.include?(key)
  end

  def self.operations
    OPERATIONS
  end

  def self.operation_keys
    OPERATION_KEYS
  end

  def self.operation_label_for(key)
    OPERATIONS.find { |operation| operation[:key] == key }&.fetch(:label)
  end

  # アクションに対応する操作キー（対応が無いアクションは nil＝判定で拒否する）
  def self.operation_for(controller_path, action_name)
    CONTROLLER_ACTION_OPERATIONS.dig(controller_path, action_name) ||
      ACTION_OPERATIONS[action_name]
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
    allowed = SCREENS.select { |screen| screen[:show_in_menu] != false && keys.include?(screen[:key]) }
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
