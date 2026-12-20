# frozen_string_literal: true

require "rails_helper"

RSpec.describe ScreenCatalog do
  it "has unique keys and labels for every screen" do
    expect(described_class.keys.uniq).to eq(described_class.keys)
    described_class.keys.each do |key|
      expect(described_class.label_for(key)).to be_present
    end
  end

  it "answers key existence, labels and grouped screens" do
    expect(described_class.key?("orders")).to be(true)
    expect(described_class.key?("areas")).to be(true)
    expect(described_class.key?("seats")).to be(true)
    expect(described_class.key?("truck_tracking")).to be(true)
    expect(described_class.key?("customer_delivery_tracking")).to be(true)
    expect(described_class.key?("truck_mileages")).to be(true)
    expect(described_class.key?("truck_fleet_forecasts")).to be(true)
    expect(described_class.key?("ticket_check_ins")).to be(true)
    expect(described_class.key?("performances")).to be(true)
    expect(described_class.key?("ticket_applications")).to be(true)
    expect(described_class.key?("unknown")).to be(false)
    expect(described_class.label_for("unknown")).to be_nil
    expect(described_class.screen_key_for_controller("orders")).to eq("orders")
    expect(described_class.screen_key_for_controller("ticket_check_ins")).to eq("ticket_check_ins")
    expect(described_class.screen_key_for_controller("artists")).to eq("artists")
    expect(described_class.screen_key_for_controller("venues")).to eq("venues")
    expect(described_class.screen_key_for_controller("seats")).to eq("seats")
    expect(described_class.screen_key_for_controller("tours")).to eq("tours")
    expect(described_class.screen_key_for_controller("sales_units")).to eq("sales_units")
    expect(described_class.screen_key_for_controller("performances")).to eq("performances")
    expect(described_class.screen_key_for_controller("ticket_applications"))
      .to eq("ticket_applications")
    expect(described_class.screen_key_for_controller("areas")).to eq("areas")
    expect(described_class.screen_key_for_controller("truck_tracking")).to eq("truck_tracking")
    expect(described_class.screen_key_for_controller("customer_delivery_tracking"))
      .to eq("customer_delivery_tracking")
    expect(described_class.screen_key_for_controller("truck_mileages")).to eq("truck_mileages")
    expect(described_class.screen_key_for_controller("truck_fleet_forecasts"))
      .to eq("truck_fleet_forecasts")
    expect(described_class.screen_key_for_controller("purchase_order_suggestions"))
      .to eq("purchase_order_suggestions")
    expect(described_class.screen_key_for_controller("stock_placement_suggestions"))
      .to eq("stock_placement_suggestions")
    expect(described_class.screen_key_for_controller("unknown")).to be_nil
    grouped = described_class.grouped
    expect(grouped.map { |g| g[:group] }).to eq(%w[概要 マスター 業務 システム])
    expect(grouped.flat_map { |g| g[:screens].map { |sc| sc[:key] } }).to eq(described_class.keys)
  end

  it "gives each audit-log storage its own screen permission" do
    expect(described_class.screen_key_for_controller("audit_logs")).to eq("audit_logs")
    expect(described_class.screen_key_for_controller("audit_logs/dynamodb"))
      .to eq("audit_logs_dynamodb")
    expect(described_class.screen_key_for_controller("audit_logs/elasticsearch"))
      .to eq("audit_logs_elasticsearch")
    expect(described_class.menu_for(%w[audit_logs_dynamodb]).flat_map { |group|
      group[:items].map { |item| item[:href] }
    }).to eq([ "/audit_logs/dynamodb" ])
  end

  it "builds the sidebar menu from accessible screens only" do
    menu = described_class.menu_for(%w[dashboard orders users])
    expect(menu.map { |g| g[:group] }).to eq(%w[概要 業務 システム])
    items = menu.flat_map { |g| g[:items] }
    expect(items.map { |i| i[:screen] }).to eq(%w[dashboard orders users])
    # サイドバー表示名・ヘッダー見出しはカタログ側の定義を使う
    expect(items.first).to eq(screen: "dashboard", label: "トップ",
                              title: "ダッシュボード", href: "/")
    expect(items.second[:title]).to eq("注文管理")
    expect(described_class.menu_for([])).to eq([])
  end

  it "maps every routed screen controller to a known screen key" do
    controllers = Rails.application.routes.routes.filter_map { |route|
      route.defaults[:controller]
    }.reject { |controller|
      controller.start_with?("api/", "rails/", "action_mailbox", "active_storage",
                             "good_job", "inertia_rails", "turbo")
    }.uniq
    # sessions（ログイン入口）と user_confirmations（未ログインで開く
    # アカウント認証）、profiles（ログインした本人だけが使う
    # プロフィール）は画面権限の対象外
    unmapped = controllers - %w[sessions user_confirmations profiles] -
               described_class::CONTROLLER_SCREENS.keys
    expect(unmapped).to be_empty
    expect(described_class::CONTROLLER_SCREENS.values - described_class.keys).to be_empty
  end

  it "maps every routed screen action to an operation (参照・追加・編集・削除)" do
    actions = Rails.application.routes.routes.filter_map { |route|
      controller = route.defaults[:controller]
      action = route.defaults[:action]
      [ controller, action ] if controller && action
    }.reject { |controller, _action|
      controller.start_with?("api/", "rails/", "action_mailbox", "active_storage",
                             "good_job", "inertia_rails", "turbo") ||
        %w[sessions user_confirmations profiles].include?(controller)
    }.uniq
    unmapped = actions.reject { |controller, action|
      described_class.operation_for(controller, action)
    }
    expect(unmapped).to be_empty
  end

  it "classifies actions by operation, with state changes as update" do
    expect(described_class.operation_for("orders", "index")).to eq("read")
    expect(described_class.operation_for("truck_tracking", "index")).to eq("read")
    expect(described_class.operation_for("customer_delivery_tracking", "show")).to eq("read")
    expect(described_class.menu_for(%w[customer_delivery_tracking])).to eq([])
    expect(AuditLogging.feature_for_controller("customer_delivery_tracking"))
      .to eq("customer_delivery_tracking")
    expect(described_class.operation_for("truck_mileages", "index")).to eq("read")
    expect(described_class.operation_for("truck_mileages", "initialize_mileage")).to eq("create")
    expect(described_class.operation_for("truck_mileages", "adjust")).to eq("create")
    expect(described_class.operation_for("truck_mileages", "synchronize")).to eq("update")
    expect(described_class.operation_for("truck_fleet_forecasts", "transfer")).to eq("update")
    expect(described_class.operation_for("payment_receipts", "index")).to eq("read")
    expect(described_class.operation_for("suppliers", "network")).to eq("read")
    expect(described_class.operation_for("orders", "new")).to eq("create")
    expect(described_class.operation_for("orders", "create")).to eq("create")
    expect(described_class.operation_for("orders", "edit")).to eq("update")
    expect(described_class.operation_for("orders", "destroy")).to eq("destroy")
    expect(described_class.operation_for("orders", "issue_tickets")).to eq("update")
    expect(described_class.operation_for("orders", "ticket_issuances")).to eq("update")
    expect(described_class.operation_for("ticket_check_ins", "index")).to eq("read")
    expect(described_class.operation_for("ticket_check_ins", "check_in")).to eq("update")
    expect(described_class.operation_for("ticket_applications", "draw")).to eq("update")
    expect(described_class.operation_for("ticket_applications", "confirm_payment")).to eq("update")
    expect(described_class.operation_for("ticket_applications", "companions")).to eq("update")
    expect(described_class.operation_for("purchase_order_suggestions", "index")).to eq("read")
    expect(described_class.operation_for("purchase_order_suggestions", "create")).to eq("create")
    expect(described_class.operation_for("stock_placement_suggestions", "create")).to eq("update")
    # 引当・入庫確定・出庫は既存レコードの状態変更なので編集
    expect(described_class.operation_for("allocations", "create")).to eq("update")
    expect(described_class.operation_for("allocations", "destroy")).to eq("update")
    expect(described_class.operation_for("inbound_receivings", "create")).to eq("update")
    expect(described_class.operation_for("shipments", "create")).to eq("update")
    # CSV取り込みは追加、書き出しは参照
    expect(described_class.operation_for("order_imports", "import_csv")).to eq("create")
    expect(described_class.operation_for("order_exports", "export")).to eq("read")
    expect(described_class.operation_for("orders", "unknown_action")).to be_nil
    expect(described_class.screen_key_for_controller("ai_agent_requests"))
      .to eq("ai_agent_requests")
    expect(described_class.operation_for("ai_agent_requests", "approve")).to eq("update")
    expect(described_class.operation_for("ai_agent_requests", "reject")).to eq("update")
    expect(described_class.operation_for(
      "ai_agent_requests", "mark_truck_purchase_order_registered"
    )).to eq("update")
    expect(described_class.operation_label_for("read")).to eq("参照")
    expect(described_class.operation_label_for("destroy")).to eq("削除")
  end
end
