# frozen_string_literal: true

# 監査ログ。システムの全操作（画面・公開API・バッチ・Webhook送信。
# 参照＝閲覧も含む）を1操作1行で記録する。
# 記録の入口は AuditLog.record! に一本化し、捕捉の仕組みは
# 画面/API が AuditLogging（コントローラ層）、変更前後の値が
# AuditLoggable（モデル層）、バッチと Webhook 送信が各ジョブに置く。
# 保持期間は無期限で、自動削除はしない。
# 記録のたびに、環境変数が設定されていれば DynamoDB へも非同期で保存する
# （AuditLogDynamodbJob。失敗しても本体の処理は止めない）。
# 画面操作は操作ユーザー（user_id / user_label）を記録する。
# 公開API・バッチ・Webhook はユーザーが無いため IP アドレスと経路で区別する。
class AuditLog < ApplicationRecord
  include HasLabels

  after_create_commit :enqueue_elasticsearch_export

  has_label :channel
  has_label :feature, fallback: true
  has_label :action, fallback: true
  has_label :result

  # 操作経路
  CHANNELS = {
    "screen" => "画面",
    "api" => "API",
    "batch" => "バッチ",
    "webhook" => "Webhook"
  }.freeze

  # 機能（検索の軸。コントローラとモデルの双方からこのキーへ寄せる）
  FEATURES = {
    "home" => "ダッシュボード",
    "warehouses" => "倉庫",
    "areas" => "エリア",
    "trucks" => "トラック",
    "truck_tracking" => "運行管理",
    "truck_mileages" => "トラック走行距離",
    "driver_work_reports" => "ドライバー勤務・点検",
    "vehicle_inspection_items" => "車両点検項目",
    "driver_deliveries" => "ドライバー配送先",
    "vehicle_terminals" => "車両端末",
    "drivers" => "ドライバー",
    "admin_message_templates" => "管理者向け定型文",
    "driver_message_templates" => "ドライバー向け定型文",
    "truck_messages" => "トラック端末メッセージ",
    "suppliers" => "仕入先",
    "customers" => "顧客",
    "artists" => "アーティスト",
    "venues" => "会場",
    "seats" => "座席",
    "tours" => "ツアー",
    "sales_units" => "販売単位",
    "performances" => "公演",
    "ticket_applications" => "チケット申込・抽選",
    "products" => "商品",
    "packing_insert_settings" => "同梱物設定",
    "coupons" => "クーポン",
    "locations" => "ロケーション",
    "shelves" => "棚",
    "disposal_reasons" => "廃棄理由",
    "return_reasons" => "返品理由",
    "stocks" => "在庫",
    "stock_transfers" => "在庫移動",
    "stock_placement_suggestions" => "在庫配置提案",
    "stock_movements" => "在庫移動台帳",
    "stocktakings" => "棚卸し",
    "inbound_schedules" => "入庫予定",
    "purchase_orders" => "発注",
    "orders" => "注文",
    "ticket_check_ins" => "入場チェックイン",
    "payment_receipts" => "入金",
    "allocations" => "在庫引当",
    "packings" => "箱割り",
    "slip_exports" => "伝票出力",
    "picking_lists" => "ピッキングリスト",
    "delivery_slips" => "配送伝票",
    "inspections" => "検品",
    "shipments" => "出庫",
    "customer_delivery_tracking" => "顧客向け配送状況",
    "returns" => "返品",
    "shortage_simulations" => "欠品シミュレーション",
    "stock_days_reports" => "在庫日数レポート",
    "stagnant_stock_reports" => "滞留在庫レポート",
    "abc_reports" => "ABC分析",
    "sales" => "売上管理",
    "demand_forecast_reports" => "需要予測",
    "truck_fleet_forecasts" => "トラック過不足予測",
    "supplier_payment_notices" => "請求管理",
    "point_reports" => "ポイントレポート",
    "point_adjustment_requests" => "ポイント増減申請",
    "inquiry_reports" => "問い合わせ分析",
    "return_reason_reports" => "返品理由集計",
    "shipment_reports" => "出荷レポート",
    "batch_runs" => "バッチ",
    "webhooks" => "Webhook",
    "inquiries" => "問い合わせ",
    "customer_mails" => "メール通知",
    "ai_assistant" => "AIアシスタント",
    "ai_weekly_reports" => "AI定期レポート",
    "ai_agent_requests" => "AIエージェント申請",
    "sessions" => "ログイン",
    "users" => "ユーザー管理",
    "roles" => "ロール権限"
  }.freeze

  # 操作（キーに無い操作はキー文字列をそのまま表示する）
  ACTIONS = {
    "index" => "一覧表示",
    "show" => "詳細表示",
    "new" => "作成画面表示",
    "create" => "作成",
    "edit" => "編集画面表示",
    "update" => "更新",
    "destroy" => "削除",
    "created" => "作成",
    "updated" => "更新",
    "deleted" => "削除",
    "allocate" => "引当",
    "release" => "引当取消",
    "issue_tickets" => "チケット発券",
    "ticket_issuances" => "チケット発券情報表示",
    "draw" => "チケット抽選",
    "confirm_payment" => "チケット代金入金確認",
    "companions" => "同行者登録",
    "check_in" => "入場チェックイン",
    "bulk_allocate" => "一括引当",
    "pack" => "箱割り",
    "unpack" => "箱割り取消",
    "bulk_pack" => "一括箱割り",
    "export" => "伝票出力",
    "bulk_export" => "一括伝票出力",
    "complete" => "配送完了",
    "delivery_slip" => "伝票表示",
    "pdf" => "PDF表示",
    "lookup" => "伝票照合",
    "network" => "ネットワーク判定",
    "preview" => "ポイント表示プレビュー",
    "check" => "検品",
    "ship" => "出庫",
    "bulk_ship" => "一括出庫",
    "confirm" => "配車確定",
    "recalculate" => "到着時間帯再計算",
    "transfer" => "トラック所属倉庫変更",
    "restock" => "在庫戻し",
    "place_order" => "発注",
    "complete" => "完了",
    "cancel" => "キャンセル",
    "approve" => "承認",
    "reject" => "却下",
    "import_form" => "CSV取り込み画面表示",
    "import_csv" => "CSV取り込み",
    "template" => "テンプレートダウンロード",
    "regenerate_secret" => "シークレット再発行",
    "ask" => "質問送信",
    "explain_anomaly" => "異常の原因候補生成",
    "create_draft" => "AI返信下書き生成",
    "create_agent_draft" => "AIエージェント下書き作成",
    "send_delivery_notice" => "顧客配送遅延通知",
    "create_truck_purchase_order" => "トラック購入発注",
    "create_stock_move" => "在庫移動",
    "mark_truck_purchase_order_registered" => "トラック購入発注の登録完了",
    "start" => "対応開始",
    "mark_unhandled" => "未対応に戻す",
    "reopen" => "再開",
    "execute" => "バッチ実行",
    "voice_token" => "通話トークン発行",
    "initialize_mileage" => "初期走行距離登録",
    "adjust" => "走行距離補正",
    "synchronize" => "位置情報から走行距離反映",
    "incoming" => "着信",
    "retry_payment_import_row" => "入金CSV行再取り込み",
    "refresh" => "期限切れ再計算",
    "expire_points" => "ポイント失効",
    "notify_point_expiry" => "ポイント失効前通知",
    "deliver" => "Webhook送信",
    "resend" => "再送",
    "payment_test" => "支払いテスト",
    "execute_operation" => "AI提案操作の実行",
    "reject_operation" => "AI提案操作の却下",
    "login" => "ログイン",
    "logout" => "ログアウト",
    "set_stopped" => "停止状態の更新",
    "issue_confirmation" => "認証リンク発行",
    "reissue_confirmation" => "認証リンク再発行",
    "update_status" => "端末状態の更新",
    "issue_confirmation_code" => "確認コード発行",
    "confirm_account" => "アカウント認証",
    "issue_password_reset" => "パスワード再設定リンク発行",
    "reset_password" => "パスワード再設定",
    "request_password_reset" => "パスワード再設定リンク発行",
    "resend_code" => "確認コード再送",
    "session_expired" => "セッション期限切れログアウト",
    "session_invalidated" => "パスワード変更による強制ログアウト",
    "start_work" => "勤務開始",
    "start_break" => "休憩開始",
    "end_break" => "休憩終了",
    "end_work" => "勤務終了",
    "finish" => "勤務終了",
    "inspection_items" => "車両点検項目一覧",
    "submit_inspection" => "車両点検登録"
  }.freeze

  RESULTS = {
    "success" => "成功",
    "failure" => "失敗",
    # 外部送金のように「途中で落ちても試行した事実を残す」操作の開始行。
    # 開始行だけあって結果行が無い場合は、結果不明として追跡する
    "started" => "開始"
  }.freeze

  # 変更前後の値の表示用ラベル（無い項目は項目名をそのまま出す）
  FIELD_LABELS = {
    "code" => "コード",
    "name" => "名称",
    "tour_id" => "ツアー",
    "sales_unit_id" => "販売単位",
    "sale_method" => "販売方法",
    "target_audience" => "対象者",
    "application_starts_at" => "申込開始日時",
    "application_ends_at" => "申込締切日時",
    "draw_at" => "抽選日時",
    "ticket_capacity" => "チケット定員",
    "performance_id" => "公演",
    "ticket_application_id" => "チケット申込",
    "priority" => "希望順位",
    "result" => "抽選結果",
    "payment_deadline_at" => "入金期限",
    "prefecture" => "都道府県",
    "municipality" => "市区町村",
    "category" => "カテゴリ",
    "weight_grams" => "重量（g）",
    "packing_type" => "梱包区分",
    "packaging_size" => "梱包サイズ区分",
    "volume_rate" => "容積率",
    "mail_delivery" => "メール便",
    "cool_delivery" => "クール便",
    "fragile" => "割れ物",
    "hazardous" => "危険物",
    "coupon" => "クーポン対象",
    "subscription_delivery" => "定期配送可否",
    "period_start" => "対象期間開始日",
    "period_end" => "対象期間終了日",
    "model" => "AIモデル",
    "generated_at" => "生成日時",
    "image_filename" => "商品画像",
    "remove_image" => "商品画像の削除",
    "discount_type" => "割引種別",
    "discount_value" => "割引値",
    "starts_on" => "開始日",
    "all_customers" => "全顧客対象",
    "coupon_id" => "クーポン",
    "coupon_code" => "クーポン番号",
    "coupon_discount_type" => "クーポン割引種別",
    "coupon_discount_value" => "クーポン割引値",
    "coupon_discount_amount" => "クーポン割引額",
    "low_stock_threshold" => "在庫下限数",
    "price" => "価格（税抜）",
    "address" => "住所",
    "quantity" => "在庫数",
    "allocated_quantity" => "引当済み数",
    "expired_quantity" => "期限切れ数",
    "lot_number" => "ロット番号",
    "expiry_date" => "賞味期限",
    "status" => "ステータス",
    "delivery_date" => "配送予定日",
    "scheduled_date" => "入庫予定日",
    "recipient_name" => "配送先氏名",
    "recipient_address" => "配送先住所",
    "recipient_phone" => "配送先電話番号",
    "carrier" => "配送業者",
    "order_number" => "注文番号",
    "unique_key" => "一意キー",
    "payment_method" => "支払い方法",
    "amount" => "金額",
    "schedule_number" => "入庫予定番号",
    "order_date" => "発注日",
    "desired_delivery_date" => "納品希望日",
    "unit_price" => "単価",
    "tax_rate" => "税率",
    "default_supplier_id" => "既定仕入先",
    "url" => "URL",
    "enabled" => "有効",
    "events" => "対象イベント",
    "product_variant_id" => "商品特性",
    "shelf_id" => "棚",
    "warehouse_id" => "倉庫",
    "supplier_id" => "仕入先",
    "customer_id" => "顧客",
    "phone" => "電話番号",
    "email" => "メールアドレス",
    "point_balance" => "ポイント残高",
    "point_revocation_debt" => "ポイント未回収分",
    "used_points" => "使用ポイント",
    "earned_points" => "付与ポイント",
    "points_earned_at" => "ポイント付与日時",
    "points_refunded_at" => "ポイント返還日時",
    "points" => "ポイント",
    "balance_after" => "処理後残高",
    "source_kind" => "付与種別",
    "granted_points" => "付与ポイント",
    "remaining_points" => "残りポイント",
    "expires_on" => "有効期限",
    "point_transaction_id" => "ポイント履歴",

    "reason" => "理由",
    "location_id" => "ロケーション",
    "disposal_reason_id" => "廃棄理由",
    "return_reason_id" => "返品理由",
    "shipment_box_id" => "伝票",
    "inspected_at" => "検品日時",
    "exported_at" => "伝票出力日時",
    "restocked_at" => "在庫戻し日時",
    "kind" => "種別",
    "total_count" => "対象件数",
    "success_count" => "成功件数",
    "failure_count" => "失敗件数",
    "error_message" => "エラー",
    "sender_type" => "発言者",
    "order_id" => "関連注文",
    "inquiry_id" => "問い合わせ",
    "customer_mail_campaign_id" => "メール通知",
    "sent_at" => "送信日時",
    "sale_date" => "売上日",
    "product_code" => "商品コード",
    "sales_code" => "販売用商品CD",
    "sku" => "SKU",
    "color" => "色",
    "size" => "サイズ",
    "product_name" => "商品名",
    "order_line_id" => "注文明細",
    "shipment_return_id" => "返品記録",
    "amount_excluding_tax" => "税抜金額",
    "tax_amount" => "税額",
    "amount_including_tax" => "税込金額",
    "closing_day" => "締め日",
    "number" => "支払い通知番号",
    "supplier_code" => "仕入先コード",
    "supplier_name" => "仕入先名",
    "period_from" => "請求期間開始日",
    "period_to" => "締め日",
    "issued_at" => "発行日時",
    "received_at" => "入金日時",
    "cancelled_at" => "取消日時",
    "tax_breakdown" => "税率別内訳",
    "supplier_payment_notice_id" => "支払い通知",
    "purchase_order_id" => "発注",
    "purchase_order_line_id" => "発注明細",
    "warehouse_label" => "納品先倉庫",
    "confirmed_at" => "認証日時",
    "role_id" => "ロール",
    "screen_key" => "画面",
    "admin" => "管理者",
    "position" => "表示順",
    "active" => "有効"
  }.freeze

  validates :channel, presence: true, inclusion: { in: CHANNELS.keys }
  validates :feature, presence: true
  validates :action, presence: true
  validates :result, presence: true, inclusion: { in: RESULTS.keys }

  after_create_commit :enqueue_dynamodb_export

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  # 一覧共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[date_from date_to feature channel].freeze

  # 監査ログ一覧の検索（日付範囲・機能・経路、いずれも任意）
  def self.filtered(date_from: nil, date_to: nil, feature: nil, channel: nil)
    scope = recent
    from = parse_date(date_from)
    to = parse_date(date_to)
    scope = scope.where(created_at: from.beginning_of_day..) if from
    scope = scope.where(created_at: ..to.end_of_day) if to
    scope = scope.where(feature: feature) if feature.present? && FEATURES.key?(feature)
    scope = scope.where(channel: channel) if channel.present? && CHANNELS.key?(channel)
    scope
  end

  def self.parse_date(value)
    return nil if value.blank?

    Date.parse(value.to_s)
  rescue Date::Error
    nil
  end

  # 記録の単一入口。subject は対象レコード（無い操作は nil）。
  # subject_label を渡すと対象ラベルの自動生成より優先する。
  # 削除済みレコードなど subject を渡せない場合は type / id を直接渡す。
  def self.record!(channel:, feature:, action:, result: "success", subject: nil,
                   subject_label: nil, subject_type: nil, subject_id: nil,
                   ip_address: nil, http_method: nil, path: nil,
                   status_code: nil, changes: {}, details: {}, user: nil)
    create!(
      channel: channel, feature: feature, action: action, result: result,
      subject_type: subject_type || subject&.class&.name,
      subject_id: subject_id || subject&.id,
      subject_label: subject_label || (subject && subject_label_for(subject)),
      ip_address: ip_address, http_method: http_method, path: path,
      status_code: status_code, field_changes: changes, details: details,
      user_id: (user || AuditContext.user)&.id,
      user_label: (user || AuditContext.user)&.label
    )
  end

  # コールバックを通さない永続化の変更も、通常のモデル変更行と同じ文脈で記録する。
  def self.record_change!(subject:, feature:, changes:)
    return unless AuditContext.active?

    context_action = AuditContext.action
    action = context_action.present? && !%w[create update destroy].include?(context_action) ?
      context_action : "updated"
    record!(
      channel: AuditContext.channel,
      feature: %w[screen api].include?(AuditContext.channel) && AuditContext.feature.present? ?
        AuditContext.feature : feature,
      action: action,
      subject: subject,
      ip_address: AuditContext.ip_address,
      http_method: AuditContext.http_method,
      path: AuditContext.path,
      changes: changes,
      details: AuditContext.details || {}
    )
    AuditContext.count_change!
  rescue => e
    Rails.logger.error("監査ログの記録に失敗しました: #{e.class}: #{e.message}")
  end

  private def enqueue_elasticsearch_export
    return unless AuditLogs::ElasticsearchClient.enabled?

    AuditLogExportJob.perform_later(id)
  rescue StandardError => e
    Rails.logger.error("監査ログのElasticsearchジョブ登録に失敗しました: #{e.class}")
  end

  # 対象レコードの表示名。Webhook の対象ラベル（Webhooks::Payload）を正とし、
  # Webhook の対象にならないモデルはここで補う。
  def self.subject_label_for(record)
    label = Webhooks::Payload.subject_label(record)
    return label if label

    case record
    when BatchRun then "バッチ ##{record.id}（#{record.kind_label}）"
    when Webhook then "Webhook #{record.name}"
    when Area then "エリア #{record.name}"
    when AreaComponent then "配送先 #{record.label}"
    when WarehouseArea then "倉庫 #{record.warehouse.label} / エリア #{record.area.name}"
    when DisposalReason then "廃棄理由 #{record.name}"
    when Artist then "アーティスト #{record.label}"
    when Venue then "会場 #{record.label}"
    when Seat then "座席 #{record.venue.name} #{record.label}"
    when Tour then "ツアー #{record.label}"
    when SalesUnit then "販売単位 #{record.label}"
    when Performance then "公演 #{record.label}"
    when TicketApplication then "チケット申込 ##{record.id}（#{record.customer.code}）"
    when ApplicationChoice then
      "申込希望 #{record.ticket_application_id} / #{record.performance.label}"
    when ReturnReason then "返品理由 #{record.name}"
    when ShipmentReturn then "返品 #{record.shipment_box.slip_number}"
    when PackingInsertSetting then "同梱物設定 ##{record.id}"
    when PackingInsertSettingItem
      "同梱物設定明細 #{record.product_registry.product_variant.sku}"
    when ShipmentBoxInsert
      "同梱物 #{record.shipment_box.slip_number} #{record.product_registry.product_variant.sku}"
    when PaymentReceipt then "入金 #{record.unique_key} / #{record.order_number}"
    when PaymentImportRow then "入金CSV行 #{record.label}"
    when StockDisposal then "在庫廃棄 ##{record.id}"
    when StockMovement then "在庫移動 #{record.sku} #{record.kind_label} #{record.quantity_delta_label}"
    when Stocktaking then "棚卸し ##{record.id}（#{record.warehouse.label}）"
    when StocktakingLine then "棚卸し明細 #{record.sku} / #{record.shelf_label}"
    when OrderPayment then "入金 #{record.order.order_number} #{record.amount}円"
    when CardPaymentHistory
      "カード履歴 #{record.order.order_number} #{record.kind_label}（#{record.status_label}）"
    when TicketIssuance then "チケット発券 ##{record.id}"
    when OrderLine then "注文明細 #{record.order.order_number} #{record.product_variant.sales_code}"
    when InboundScheduleLine
      "入庫予定明細 #{record.inbound_schedule.schedule_number} #{record.product_variant.sku}"
    when PurchaseOrder then "発注 #{record.order_number}"
    when PointTransaction
      record.order_number.present? ? "ポイント履歴 #{record.order_number}" : "ポイント履歴（#{record.kind_label}）"
    when PointAdjustmentRequest
      "ポイント増減申請 ##{record.id}（#{record.customer.code}）"
    when PointLot then "ポイントロット ##{record.id}"
    when PointExpiryNotice then "ポイント失効前通知 ##{record.id}"
    when PointLotConsumption then "ポイントロット消費 ##{record.id}"
    when PurchaseOrderLine
      "発注明細 #{record.purchase_order.order_number} #{record.product_variant.sku}"
    when ShortageSimulationRun then "欠品シミュレーション ##{record.id}"
    when Inquiry then "問い合わせ ##{record.id}"
    when InquiryMessage then "問い合わせ発言 ##{record.id}"
    when AiConversation then "AI会話 ##{record.id}"
    when AiMessage then "AI発言 ##{record.id}"
    when AiOperationProposal then "AI操作提案 ##{record.id}（#{record.kind_label} #{record.order_number}）"
    when AiWeeklyReport then "AI定期レポート #{record.period_label}"
    when AiAgentRequest then "AIエージェント申請 ##{record.id}（#{record.action_type_label}）"
    when TruckPurchaseOrder
      record.label
    when AiAnomalyExplanation then "AI異常検知 #{record.kind_label}（#{record.detected_on}）"
    when CustomerMailCampaign then "メール通知 ##{record.id}"
    when CustomerMailDelivery then "メール送信履歴 ##{record.id}"
    when SalesRecord then "#{record.kind_label} #{record.order_number} #{record.sales_code}"
    when SupplierPaymentNotice then "支払い通知 #{record.number}"
    when SupplierPaymentNoticeLine
      "支払い通知明細 #{record.supplier_payment_notice.number} #{record.sales_code}"
    when User then "ユーザー #{record.label}"
    when Role then "ロール #{record.name}"
    when RolePermission then "ロール権限 #{record.role&.name} / #{record.screen_label}"
    when SupplierPaymentDestination
      "支払い先 #{record.supplier.code} #{record.currency}"
    when Truck then "トラック #{record.vehicle_number}"
    when TruckMileageEntry then record.label
    when TruckCall then "通話履歴 ##{record.id}（#{record.vehicle_terminal&.terminal_code || "端末不明"}）"
    when VehicleTerminal then record.label
    when VehicleInspectionItem then record.label
    when Driver then record.label
    when AdminMessageTemplate then "管理者向け定型文 ##{record.id}"
    when DriverMessageTemplate then "ドライバー向け定型文 ##{record.id}"
    when TruckMessage then "トラックメッセージ ##{record.id}（#{record.vehicle_terminal.terminal_code}）"
    when Coupon then "クーポン #{record.code}"
    when CouponCustomer then "クーポン対象顧客 #{record.coupon.code} #{record.customer.code}"
    when ProductVariantCoupon then "クーポン紐付け #{record.product_variant.sales_code} #{record.coupon.code}"
    when ProductPlan then "商品企画 #{record.code}"
    when ProductVariant then "商品特性 #{record.sales_code} / #{record.sku}"
    when ProductRegistry then "商品戸籍 #{record.product_variant.sku}"
    end
  end

  private

  # 外部保存が無効（環境変数未設定）なら何もしない。投入に失敗しても記録は残す
  def enqueue_dynamodb_export
    return unless AuditLogs::DynamodbClient.enabled?

    AuditLogDynamodbJob.perform_later(id)
  rescue => e
    Rails.logger.error("監査ログの DynamoDB 保存ジョブの投入に失敗しました: #{e.class}: #{e.message}")
  end
end
