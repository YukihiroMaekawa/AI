# frozen_string_literal: true

# 画面・公開API の全リクエストを監査ログに記録する共通処理。
# around_action で AuditContext（経路・IP・機能・操作）を設定し、
# モデル層の変更捕捉（AuditLoggable）がその文脈で変更行を書く。
# 変更行が書かれなかったリクエスト（参照、失敗した書き込み）は、
# 処理の最後に「リクエスト行」を1件書く。
# 監査ログ画面自身の閲覧は記録しない（自己参照でログが膨らみ、
# 本来の監査を妨げるため。仕様書 audit-logs.md に明記）。
module AuditLogging
  extend ActiveSupport::Concern

  # コントローラから引く機能キー（AuditLog::FEATURES のキーへ寄せる）
  FEATURE_BY_CONTROLLER = {
    "home" => "home",
    "warehouses" => "warehouses",
    "suppliers" => "suppliers",
    "supplier_payment_destinations" => "suppliers",
    "customers" => "customers",
    "customer_point_adjustments" => "customers",
    "product_plans" => "products",
    "products" => "products",
    "coupons" => "coupons",
    "locations" => "locations",
    "shelves" => "shelves",
    "shelf_qr_labels" => "shelves",
    "disposal_reasons" => "disposal_reasons",
    "return_reasons" => "return_reasons",
    "shipment_returns" => "returns",
    "shortage_simulations" => "shortage_simulations",
    "stock_days_reports" => "stock_days_reports",
    "stagnant_stock_reports" => "stagnant_stock_reports",
    "abc_reports" => "abc_reports",
    "sales_reports" => "sales",
    "point_reports" => "point_reports",
    "stocks" => "stocks",
    "stock_exports" => "stocks",
    "stock_disposals" => "stocks",
    "stock_transfers" => "stock_transfers",
    "inbound_schedules" => "inbound_schedules",
    "inbound_imports" => "inbound_schedules",
    "inbound_schedule_exports" => "inbound_schedules",
    "inbound_receivings" => "inbound_schedules",
    "purchase_orders" => "purchase_orders",
    "orders" => "orders",
    "order_point_previews" => "orders",
    "order_imports" => "orders",
    "order_exports" => "orders",
    "allocations" => "allocations",
    "allocation_list" => "allocations",
    "packing_list" => "packings",
    "slip_exports" => "slip_exports",
    "picking_lists" => "picking_lists",
    "delivery_slips" => "delivery_slips",
    "inspections" => "inspections",
    "shipments" => "shipments",
    "batch_runs" => "batch_runs",
    "webhooks" => "webhooks",
    "webhook_deliveries" => "webhooks",
    "inquiries" => "inquiries",
    "inquiry_messages" => "inquiries",
    "ai_assistant" => "ai_assistant",
    "customer_mails" => "customer_mails",
    "sessions" => "sessions",
    "users" => "users",
    "user_confirmations" => "users",
    "profiles" => "users",
    "roles" => "roles"
  }.freeze

  # 書き込みメソッドでも中身は参照だけの操作（変更行が無くても失敗にしない）
  READ_LIKE_ACTIONS = %w[lookup login logout preview].freeze

  included do
    around_action :record_audit_log
  end

  private

  # 経路（画面が既定。API 側は Api::V1::BaseController が上書きする）
  def audit_channel
    "screen"
  end

  def record_audit_log
    setup_audit_context
    yield
  ensure
    write_audit_request_row
  end

  def setup_audit_context
    AuditContext.channel = audit_channel
    AuditContext.ip_address = request.remote_ip
    AuditContext.feature = audit_feature
    AuditContext.action = audit_action_name
    AuditContext.http_method = request.method
    AuditContext.path = request.path
    AuditContext.disabled = audit_excluded?
    AuditContext.user = respond_to?(:current_user, true) ? current_user : nil
  end

  # 監査ログに残す操作キー（既定はアクション名。ログイン等は上書きする）
  def audit_action_name
    action_name
  end

  # 監査ログ画面自身は記録対象外
  def audit_excluded?
    controller_path == "audit_logs"
  end

  def audit_feature
    key = controller_path.sub(%r{\Aapi/v1/}, "")
    FEATURE_BY_CONTROLLER[key] || key
  end

  # 変更行が無いリクエストについて、リクエスト行を1件書く。
  # 判定: HTTP エラーは失敗。参照（GET）は成功。書き込みで変更が
  # 永続化されなかったものは失敗（バリデーションエラー・ガード抵触）。
  # 監査の失敗で本来のリクエストを止めないよう、例外は握って記録する。
  def write_audit_request_row
    return unless AuditContext.active?
    return if AuditContext.change_count.to_i > 0

    status = response&.status
    AuditLog.record!(
      channel: AuditContext.channel,
      feature: AuditContext.feature,
      action: audit_action_name,
      result: audit_request_result(status),
      ip_address: AuditContext.ip_address,
      http_method: AuditContext.http_method,
      path: AuditContext.path,
      status_code: status
    )
  rescue => e
    Rails.logger.error("監査ログの記録に失敗しました: #{e.class}: #{e.message}")
  end

  def audit_request_result(status)
    return AuditContext.result_override if AuditContext.result_override
    return "failure" if status && status >= 400
    return "success" if request.get? || request.head?
    return "success" if READ_LIKE_ACTIONS.include?(audit_action_name)

    "failure"
  end
end
