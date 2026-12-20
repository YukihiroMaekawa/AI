# frozen_string_literal: true

require "rails_helper"

# 監査ログの対応表（機能キー・操作ラベル・対象ラベル）の網羅を担保する。
# 対応表に欠落があると、バッチ経由の変更行は機能キーが nil になって
# 検証失敗が握り潰され、記録自体が落ちる（実際に起きた）。
# モデル・コントローラ・アクションを追加したら対応表への追加も必須。
RSpec.describe "audit log coverage" do
  # 監査ログ画面自身は自己参照回避のため記録対象外（AuditLogging 参照）
  def excluded_controllers
    %w[audit_logs audit_logs/dynamodb audit_logs/elasticsearch]
  end

  # フレームワーク・gem 由来のルート
  def framework_prefixes
    %w[rails/ action_mailbox active_storage good_job inertia_rails turbo]
  end

  def audit_loggable_models
    Rails.application.eager_load!
    ApplicationRecord.descendants.select { |model| model.include?(AuditLoggable) }
  end

  def routed_controllers_and_actions
    Rails.application.routes.routes.filter_map { |route|
      controller = route.defaults[:controller]
      action = route.defaults[:action]
      [ controller, action ] if controller && action
    }.reject { |controller, _|
      framework_prefixes.any? { |prefix| controller.start_with?(prefix) }
    }.uniq
  end

  it "every AuditLoggable model has a feature key in FEATURES" do
    missing = audit_loggable_models.map(&:name) - AuditLoggable::FEATURE_BY_MODEL.keys
    expect(missing).to be_empty

    unknown = AuditLoggable::FEATURE_BY_MODEL.values - AuditLog::FEATURES.keys
    expect(unknown).to be_empty
  end

  it "FEATURE_BY_MODEL has no stale entries" do
    stale = AuditLoggable::FEATURE_BY_MODEL.keys - audit_loggable_models.map(&:name)
    expect(stale).to be_empty
  end

  it "every routed controller has a feature key in FEATURES" do
    # AuditLogging#audit_feature と同じく api/v1/ 接頭辞を除いて引く。
    # 対応の正は画面カタログで、監査側は差分（FEATURE_OVERRIDES）だけを持つ
    controllers = routed_controllers_and_actions.map(&:first).uniq
                  .map { |controller| controller.sub(%r{\Aapi/v1/}, "") }.uniq
    covered = ScreenCatalog::CONTROLLER_SCREENS.keys |
              AuditLogging::FEATURE_OVERRIDES.keys
    missing = controllers - excluded_controllers - covered
    expect(missing).to be_empty

    features = (covered - excluded_controllers)
               .map { |controller| AuditLogging.feature_for_controller(controller) }
    unknown = features - AuditLog::FEATURES.keys
    expect(unknown).to be_empty
  end

  it "FEATURE_OVERRIDES only holds entries that differ from the screen catalog" do
    redundant = AuditLogging::FEATURE_OVERRIDES.select { |controller, feature|
      ScreenCatalog.screen_key_for_controller(controller) == feature
    }
    expect(redundant).to be_empty
  end

  it "every routed action has a label in ACTIONS" do
    actions = routed_controllers_and_actions
              .reject { |controller, _| excluded_controllers.include?(controller) }
              .map(&:last).uniq
    missing = actions - AuditLog::ACTIONS.keys
    expect(missing).to be_empty
  end

  # 対象ラベルの検証ケース。関連を最小限持つ未保存インスタンスと期待ラベル。
  # AuditLoggable なモデルを追加したらここへの追加も必須
  # （下のキー網羅 assert で強制する）。例外は握り潰さないため、
  # ラベル生成分岐内の typo 等もそのまま失敗になる。
  def subject_label_cases
    warehouse = Warehouse.new(code: "WH-1")
    truck = Truck.new(vehicle_number: "TR-1")
    location = Location.new(code: "LOC-1", warehouse: warehouse)
    shelf = Shelf.new(code: "SH-1", location: location)
    product = Product.new(code: "SKU-1", name: "商品")
    variant = ProductVariant.new(product: product, sales_code: "SKU-1", sku: "SKU-1")
    registry = ProductRegistry.new(product_variant: variant)
    order = Order.new(payment_method: "credit_card", order_number: "ORD-1")
    order_line = OrderLine.new(order: order, product_variant: variant)
    ticket_tour = Tour.new(code: "TOUR-1", name: "夏フェス")
    ticket_sales_unit = SalesUnit.new(tour: ticket_tour, code: "FC", name: "ファンクラブ")
    performance = Performance.new(
      tour: ticket_tour, venue: Venue.new(code: "VEN-1", name: "テスト会場"),
      code: "PERF-1", starts_at: Time.zone.parse("2026-12-20 18:00"),
      ticket_capacity: 100
    )
    ticket_application = TicketApplication.new(
      id: 1, customer: Customer.new(code: "CUS-1"), sales_unit: ticket_sales_unit,
      quantity: 2, status: "applying"
    )
    application_choice = ApplicationChoice.new(
      id: 1, ticket_application_id: 1, ticket_application: ticket_application,
      performance: performance,
      product_variant: variant, priority: 1
    )
    inbound_schedule = InboundSchedule.new(schedule_number: "INB-1")
    purchase_order = PurchaseOrder.new(order_number: "PO-1")
    shipment_box = ShipmentBox.new(slip_number: "DSP-1")
    allocation = Allocation.new(order_line: order_line)
    # has_one through は未保存レコードでは辿れないため関連先を明示する
    allocation.association(:order).target = order

    {
      "Area" => [ Area.new(name: "東京東部"), "エリア 東京東部" ],
      "AreaComponent" => [
        AreaComponent.new(area: Area.new(name: "東京東部"), prefecture: "東京都",
                          municipality: "足立区"),
        "配送先 東京都足立区"
      ],
      "AiConversation" => [ AiConversation.new(id: 1), "AI会話 #1" ],
      "AiAnomalyExplanation" => [
        AiAnomalyExplanation.new(kind: "payment_failures",
                                 detected_on: Date.new(2026, 12, 19)),
        "AI異常検知 決済失敗の急増（2026-12-19）"
      ],
      "Inquiry" => [ Inquiry.new(id: 1), "問い合わせ #1" ],
      "InquiryMessage" => [ InquiryMessage.new(id: 1), "問い合わせ発言 #1" ],
      "AiMessage" => [ AiMessage.new(id: 1), "AI発言 #1" ],
      "AiOperationProposal" => [
        AiOperationProposal.new(id: 1, kind: "allocate_order", order_number: "ORD-1"),
        "AI操作提案 #1（注文を引当 ORD-1）"
      ],
      "AiWeeklyReport" => [
        AiWeeklyReport.new(period_start: Date.new(2026, 12, 7),
                           period_end: Date.new(2026, 12, 13)),
        "AI定期レポート 2026/12/07〜2026/12/13"
      ],
      "AiAgentRequest" => [
        AiAgentRequest.new(id: 1, action_type: "purchase_order_draft"),
        "AIエージェント申請 #1（発注下書き）"
      ],
      "TruckPurchaseOrder" => [
        TruckPurchaseOrder.new(id: 1), "トラック購入発注 #1"
      ],
      "Allocation" => [ allocation, "注文 ORD-1" ],
      "BatchRun" => [ BatchRun.new(id: 1, kind: "bulk_allocation"), "バッチ #1（一括引当）" ],
      "Driver" => [ Driver.new(driver_code: "DRV-1", name: "山田太郎"), "ドライバー DRV-1 山田太郎" ],
      "AdminMessageTemplate" => [
        AdminMessageTemplate.new(id: 1), "管理者向け定型文 #1"
      ],
      "DriverMessageTemplate" => [
        DriverMessageTemplate.new(id: 1), "ドライバー向け定型文 #1"
      ],
      "TruckMessage" => [
        TruckMessage.new(id: 1, vehicle_terminal: VehicleTerminal.new(terminal_code: "TERM-1")),
        "トラックメッセージ #1（TERM-1）"
      ],
      "DisposalReason" => [ DisposalReason.new(name: "破損"), "廃棄理由 破損" ],
      "Artist" => [
        Artist.new(code: "ART-1", name: "テストバンド"), "アーティスト ART-1 テストバンド"
      ],
      "InboundSchedule" => [ inbound_schedule, "入庫予定 INB-1" ],
      "InboundScheduleLine" => [
        InboundScheduleLine.new(inbound_schedule: inbound_schedule, product_variant: variant),
        "入庫予定明細 INB-1 SKU-1"
      ],
      "Location" => [ location, "ロケーション WH-1/LOC-1" ],
      "Truck" => [ truck, "トラック TR-1" ],
      "TruckMileageEntry" => [
        TruckMileageEntry.new(truck: truck, mileage_date: Date.new(2026, 12, 19)),
        "トラック走行距離 TR-1（2026-12-19）"
      ],
      "TruckCall" => [
        TruckCall.new(id: 1, vehicle_terminal: VehicleTerminal.new(terminal_code: "TERM-1")),
        "通話履歴 #1（TERM-1）"
      ],
      "VehicleTerminal" => [
        VehicleTerminal.new(terminal_code: "VT-1"), "車両端末 VT-1"
      ],
      "VehicleInspectionItem" => [
        VehicleInspectionItem.new(name: "ブレーキ"), "車両点検項目 ブレーキ"
      ],
      "Venue" => [ Venue.new(code: "VEN-1", name: "テスト会場"), "会場 VEN-1 テスト会場" ],
      "Seat" => [
        Seat.new(venue: Venue.new(code: "VEN-1", name: "テスト会場"), seat_type: "アリーナA",
                 row_number: 1, seat_number: 1),
        "座席 テスト会場 アリーナA 1列1番"
      ],
      "Order" => [ order, "注文 ORD-1" ],
      "OrderPayment" => [
        OrderPayment.new(order: order, amount: 1100), "入金 ORD-1 1100円"
      ],
      "PaymentReceipt" => [
        PaymentReceipt.new(unique_key: "receipt-1", order_number: "ORD-1"),
        "入金 receipt-1 / ORD-1"
      ],
      "PaymentImportRow" => [
        PaymentImportRow.new(
          payment_import_file: PaymentImportFile.new(object_key: "bank_transfer/receipts.csv"),
          line_number: 2
        ),
        "入金CSV行 bank_transfer/receipts.csv（2行目）"
      ],
      "CardPaymentHistory" => [
        CardPaymentHistory.new(order: order, kind: "authorization", status: "succeeded"),
        "カード履歴 ORD-1 1円与信（成功）"
      ],
      "TicketIssuance" => [ TicketIssuance.new(id: 1), "チケット発券 #1" ],
      "Performance" => [ performance, "公演 PERF-1 テスト会場 2026-12-20 18:00" ],
      "TicketApplication" => [ ticket_application, "チケット申込 #1（CUS-1）" ],
      "ApplicationChoice" => [
        application_choice, "申込希望 1 / PERF-1 テスト会場 2026-12-20 18:00"
      ],
      "OrderLine" => [ order_line, "注文明細 ORD-1 SKU-1" ],
      "PackingRun" => [ PackingRun.new(id: 1), "箱割り番号 1" ],
      "PackingInsertSetting" => [ PackingInsertSetting.new(id: 1), "同梱物設定 #1" ],
      "PackingInsertSettingItem" => [
        PackingInsertSettingItem.new(product_registry: registry),
        "同梱物設定明細 SKU-1"
      ],
      "Product" => [ product, "商品 SKU-1" ],
      "ProductVariant" => [ variant, "商品特性 SKU-1 / SKU-1" ],
      "ProductRegistry" => [ registry, "商品戸籍 SKU-1" ],
      "PurchaseOrder" => [ purchase_order, "発注 PO-1" ],
      "PurchaseOrderLine" => [
        PurchaseOrderLine.new(purchase_order: purchase_order, product_variant: variant),
        "発注明細 PO-1 SKU-1"
      ],
      "ReturnReason" => [ ReturnReason.new(name: "不良品"), "返品理由 不良品" ],
      "Shelf" => [ shelf, "棚 WH-1/LOC-1/SH-1" ],
      "ShipmentBox" => [ shipment_box, "伝票 DSP-1" ],
      "ShipmentBoxInsert" => [
        ShipmentBoxInsert.new(shipment_box: shipment_box, product_registry: registry),
        "同梱物 DSP-1 SKU-1"
      ],
      "ShipmentReturn" => [
        ShipmentReturn.new(shipment_box: shipment_box), "返品 DSP-1"
      ],
      "ShortageSimulationRun" => [
        ShortageSimulationRun.new(id: 1), "欠品シミュレーション #1"
      ],
      "Stock" => [
        Stock.new(product_variant: variant, shelf: shelf), "在庫 SKU-1（LOC-1 棚SH-1）"
      ],
      "StockDisposal" => [ StockDisposal.new(id: 1), "在庫廃棄 #1" ],
      "StockMovement" => [
        StockMovement.new(sku: "SKU-1", kind: "inbound", quantity_delta: 5),
        "在庫移動 SKU-1 入庫 +5"
      ],
      "Stocktaking" => [
        Stocktaking.new(id: 1, warehouse: Warehouse.new(code: "WH-1", name: "メイン倉庫")),
        "棚卸し #1（WH-1 メイン倉庫）"
      ],
      "StocktakingLine" => [
        StocktakingLine.new(sku: "SKU-1", shelf_label: "LOC-1 / 棚SH-1"),
        "棚卸し明細 SKU-1 / LOC-1 / 棚SH-1"
      ],
      "Supplier" => [ Supplier.new(code: "SUP-1"), "仕入先 SUP-1" ],
      "SupplierPaymentDestination" => [
        SupplierPaymentDestination.new(supplier: Supplier.new(code: "SUP-1"), currency: "USDT"),
        "支払い先 SUP-1 USDT"
      ],
      "Customer" => [ Customer.new(code: "CUS-1"), "顧客 CUS-1" ],
      "PointTransaction" => [
        PointTransaction.new(order_number: "ORD-1"), "ポイント履歴 ORD-1"
      ],
      "PointAdjustmentRequest" => [
        PointAdjustmentRequest.new(id: 1, customer: Customer.new(code: "CUS-1")),
        "ポイント増減申請 #1（CUS-1）"
      ],
      "PointLot" => [ PointLot.new(id: 1), "ポイントロット #1" ],
      "PointExpiryNotice" => [ PointExpiryNotice.new(id: 1), "ポイント失効前通知 #1" ],
      "PointLotConsumption" => [
        PointLotConsumption.new(id: 1), "ポイントロット消費 #1"
      ],
      "Warehouse" => [ warehouse, "倉庫 WH-1" ],
      "WarehouseArea" => [
        WarehouseArea.new(
          warehouse: Warehouse.new(code: "WH-1", name: "メイン倉庫"),
          area: Area.new(name: "東京東部")
        ),
        "倉庫 WH-1 メイン倉庫 / エリア 東京東部"
      ],
      "Webhook" => [ Webhook.new(name: "通知先"), "Webhook 通知先" ],
      "CustomerMailCampaign" => [
        CustomerMailCampaign.new(id: 1), "メール通知 #1"
      ],
      "CustomerMailDelivery" => [
        CustomerMailDelivery.new(id: 1), "メール送信履歴 #1"
      ],
      "User" => [
        User.new(email: "admin@example.com", name: "管理者"), "ユーザー 管理者（admin@example.com）"
      ],
      "Role" => [ Role.new(name: "管理者"), "ロール 管理者" ],
      "RolePermission" => [
        RolePermission.new(role: Role.new(name: "担当者"), screen_key: "orders"),
        "ロール権限 担当者 / 注文"
      ],
      "SupplierPaymentNotice" => [
        SupplierPaymentNotice.new(number: "PAY-202612-000001"),
        "支払い通知 PAY-202612-000001"
      ],
      "SupplierPaymentNoticeLine" => [
        SupplierPaymentNoticeLine.new(
          supplier_payment_notice: SupplierPaymentNotice.new(number: "PAY-202612-000001"),
          sales_code: "SKU-1"
        ),
        "支払い通知明細 PAY-202612-000001 SKU-1"
      ],
      "SalesRecord" => [
        SalesRecord.new(kind: "sale", order_number: "ORD-1", product_code: "SKU-1", sales_code: "SKU-1", sku: "SKU-1"),
        "売上 ORD-1 SKU-1"
      ],
      "Coupon" => [ Coupon.new(code: "CPN-1"), "クーポン CPN-1" ],
      "CouponCustomer" => [
        CouponCustomer.new(coupon: Coupon.new(code: "CPN-1"),
                           customer: Customer.new(code: "CUS-1")),
        "クーポン対象顧客 CPN-1 CUS-1"
      ],
      "ProductPlan" => [ ProductPlan.new(code: "2026SS"), "商品企画 2026SS" ],
      "Tour" => [ Tour.new(code: "TOUR-1", name: "夏フェス"), "ツアー TOUR-1 夏フェス" ],
      "SalesUnit" => [
        SalesUnit.new(tour: Tour.new(code: "TOUR-1"), code: "FC", name: "ファンクラブ"),
        "販売単位 TOUR-1-FC ファンクラブ"
      ],
      "ProductVariantCoupon" => [
        ProductVariantCoupon.new(product_variant: variant, coupon: Coupon.new(code: "CPN-1")),
        "クーポン紐付け SKU-1 CPN-1"
      ]
    }
  end

  it "subject_label_for returns the expected label for every AuditLoggable model" do
    cases = subject_label_cases
    expect(cases.keys.sort).to eq(audit_loggable_models.map(&:name).sort)

    cases.each do |model_name, (record, expected_label)|
      expect(AuditLog.subject_label_for(record)).to eq(expected_label),
             "subject_label_for(#{model_name})"
    end
  end

  # 実害の再現防止: バッチ文脈で作られる欠品シミュレーション実行が
  # 機能キー付きで記録されること（対応表の欠落で記録が落ちていた）
  it "records a shortage simulation run created in a batch context" do
    batch = BatchRun.create!(kind: "shortage_simulation", status: "processing")
    run = nil
    AuditContext.set(channel: "batch", action: "execute") do
      run = ShortageSimulationRun.create!(
        batch_run: batch, trigger: "auto", executed_at: Time.current
      )
    end

    log = AuditLog.find_by(subject_type: "ShortageSimulationRun", subject_id: run.id)
    expect(log).to be_present
    expect(log.feature).to eq("shortage_simulations")
    expect(log.subject_label).to eq("欠品シミュレーション ##{run.id}")
  end
end
