# frozen_string_literal: true

# モデルの作成・更新・削除を監査ログの「変更行」として記録する concern。
# WebhookNotifiable と同じ捕捉方式（作成・更新は after_commit、
# 削除は削除直前に値を捕捉して after_commit で記録）。
# 記録は AuditContext（リクエスト／ジョブの文脈）がある場合だけ行い、
# 経路・IP・入口の機能と操作は文脈から引き継ぐ。
# 変更前後の値からは、機微な値（シークレット等）とタイムスタンプを除く。
module AuditLoggable
  extend ActiveSupport::Concern

  # モデルから引く機能キー。画面・API では入口の機能（文脈）を優先し、
  # バッチ・Webhook の文脈では対象モデルから引いたこの表を使う。
  FEATURE_BY_MODEL = {
    "Warehouse" => "warehouses",
    "Area" => "areas",
    "AreaComponent" => "areas",
    "WarehouseArea" => "warehouses",
    "Truck" => "trucks",
    "TruckMileageEntry" => "truck_mileages",
    "TruckCall" => "trucks",
    "VehicleTerminal" => "vehicle_terminals",
    "Driver" => "drivers",
    "VehicleInspectionItem" => "vehicle_inspection_items",
    "AdminMessageTemplate" => "admin_message_templates",
    "DriverMessageTemplate" => "driver_message_templates",
    "TruckMessage" => "truck_messages",
    "Location" => "locations",
    "Shelf" => "shelves",
    "Product" => "products",
    "ProductPlan" => "products",
    "ProductVariant" => "products",
    "ProductRegistry" => "products",
    "Artist" => "artists",
    "Venue" => "venues",
    "Seat" => "seats",
    "Tour" => "tours",
    "SalesUnit" => "sales_units",
    "Performance" => "performances",
    "TicketApplication" => "ticket_applications",
    "ApplicationChoice" => "ticket_applications",
    "PackingInsertSetting" => "packing_insert_settings",
    "PackingInsertSettingItem" => "packing_insert_settings",
    "Supplier" => "suppliers",
    "SupplierPaymentDestination" => "suppliers",
    "Customer" => "customers",
    "PointTransaction" => "customers",
    "PointAdjustmentRequest" => "point_adjustment_requests",
    "PointLot" => "customers",
    "PointExpiryNotice" => "customers",
    "PointLotConsumption" => "customers",
    "DisposalReason" => "disposal_reasons",
    "ReturnReason" => "return_reasons",
    "ShipmentReturn" => "returns",
    "Stock" => "stocks",
    "StockDisposal" => "stocks",
    "StockMovement" => "stock_movements",
    "Stocktaking" => "stocktakings",
    "StocktakingLine" => "stocktakings",
    "Order" => "orders",
    "OrderPayment" => "orders",
    "TicketIssuance" => "orders",
    "PaymentReceipt" => "payment_receipts",
    "PaymentImportRow" => "batch_runs",
    "CardPaymentHistory" => "orders",
    "OrderLine" => "orders",
    "InboundSchedule" => "inbound_schedules",
    "InboundScheduleLine" => "inbound_schedules",
    "PurchaseOrder" => "purchase_orders",
    "PurchaseOrderLine" => "purchase_orders",
    "Allocation" => "allocations",
    "ShipmentBox" => "shipments",
    "ShipmentBoxInsert" => "packings",
    "PackingRun" => "packings",
    "BatchRun" => "batch_runs",
    "ShortageSimulationRun" => "shortage_simulations",
    "Webhook" => "webhooks",
    "Inquiry" => "inquiries",
    "InquiryMessage" => "inquiries",
    "AiConversation" => "ai_assistant",
    "AiMessage" => "ai_assistant",
    "AiOperationProposal" => "ai_assistant",
    "AiWeeklyReport" => "ai_weekly_reports",
    "AiAnomalyExplanation" => "ai_assistant",
    "AiAgentRequest" => "ai_agent_requests",
    "TruckPurchaseOrder" => "ai_agent_requests",
    "CustomerMailCampaign" => "customer_mails",
    "CustomerMailDelivery" => "customer_mails",
    "SalesRecord" => "sales",
    "SupplierPaymentNotice" => "supplier_payment_notices",
    "SupplierPaymentNoticeLine" => "supplier_payment_notices",
    "User" => "users",
    "Role" => "roles",
    "RolePermission" => "roles",
    "Coupon" => "coupons",
    "CouponCustomer" => "coupons",
    "ProductVariantCoupon" => "coupons"
  }.freeze

  # 変更前後の値に残さない項目（タイムスタンプと、名前から機微と分かるもの）
  IGNORED_ATTRIBUTES = %w[id created_at updated_at].freeze
  SENSITIVE_PATTERN = /secret|token|password|api_key/

  included do
    after_commit :record_audit_created, on: :create
    after_commit :record_audit_updated, on: :update
    before_destroy :capture_audit_deleted_values, prepend: true
    after_commit :record_audit_deleted, on: :destroy
  end

  class_methods do
    # モデル固有に追加で除外する項目（既定はなし）
    def audit_excluded_attributes(value = nil)
      @audit_excluded_attributes = value if value
      @audit_excluded_attributes || []
    end
  end

  private

  def record_audit_created
    write_audit_log("created", create_changes)
  end

  def record_audit_updated
    write_audit_log("updated", saved_changes)
  end

  # 削除後は関連データが読めない場合があるため、値とラベルは削除直前に捕捉する
  # （WebhookNotifiable の削除ペイロード捕捉と同じ方式）。
  def capture_audit_deleted_values
    @audit_deleted_changes = audit_snapshot(attributes)
    @audit_deleted_label = AuditLog.subject_label_for(self)
  end

  def record_audit_deleted
    write_audit_log("deleted", @audit_deleted_changes || {}, deleted: true)
  end

  # 変更行を1件書く。監査の失敗で業務処理を止めないよう、例外は握って記録する。
  def write_audit_log(change_action, raw_changes, deleted: false)
    return unless AuditContext.active?

    AuditLog.record!(
      channel: AuditContext.channel,
      feature: audit_feature,
      action: audit_action(change_action),
      subject: deleted ? nil : self,
      subject_type: deleted ? self.class.name : nil,
      subject_id: deleted ? id : nil,
      subject_label: deleted ? @audit_deleted_label : AuditLog.subject_label_for(self),
      ip_address: AuditContext.ip_address,
      http_method: AuditContext.http_method,
      path: AuditContext.path,
      changes: sanitize_changes(raw_changes, deleted: deleted),
      details: AuditContext.details || {}
    )
    AuditContext.count_change!
  rescue => e
    Rails.logger.error("監査ログの記録に失敗しました: #{e.class}: #{e.message}")
  end

  # 機能キー。画面・API は入口の機能を優先し、それ以外はモデルから引く。
  def audit_feature
    return AuditContext.feature if %w[screen api].include?(AuditContext.channel) && AuditContext.feature.present?

    FEATURE_BY_MODEL[self.class.name] || AuditContext.feature
  end

  # 操作キー。入口の操作（引当・箱割り等）があればそれを使い、
  # 無ければ変更種別（作成・更新・削除）を使う。
  def audit_action(change_action)
    context_action = AuditContext.action
    return change_action if context_action.blank?
    return change_action if %w[create update destroy].include?(context_action)

    context_action
  end

  # 作成時の変更前後の値（前は全て nil）
  def create_changes
    audit_snapshot(attributes).transform_values { |value| [ nil, value ] }
  end

  # { 項目 => [変更前, 変更後] } の形に整え、除外項目と機微な値を落とす。
  # 削除時は値の向きを [値, nil] にする。
  def sanitize_changes(raw_changes, deleted: false)
    raw_changes.each_with_object({}) do |(name, pair), result|
      next if audit_excluded?(name)

      before, after = deleted ? [ pair, nil ] : pair
      result[name.to_s] = [ audit_value(before), audit_value(after) ]
    end
  end

  # スナップショット用に、除外項目を落として JSON 化できる値へ寄せる
  def audit_snapshot(attrs)
    attrs.each_with_object({}) do |(name, value), result|
      next if audit_excluded?(name) || value.nil?

      result[name.to_s] = audit_value(value)
    end
  end

  def audit_excluded?(name)
    name = name.to_s
    IGNORED_ATTRIBUTES.include?(name) || name.match?(SENSITIVE_PATTERN) ||
      self.class.audit_excluded_attributes.map(&:to_s).include?(name)
  end

  # JSONB に保存できる形へ寄せる（日付・時刻は文字列、他はそのまま）
  def audit_value(value)
    case value
    when Date, Time, DateTime then value.iso8601
    when BigDecimal then value.to_s
    else value
    end
  end
end
