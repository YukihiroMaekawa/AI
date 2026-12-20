# frozen_string_literal: true

# E2Eテスト用の初期データ投入スクリプト。
# 実行: bin/rails runner -e test e2e/seed.rb（Playwright の global-setup から呼ばれる）
# 全データを消してから決まったデータを作り直し、画面テストで使う注文番号や
# 検品用QRコードの内容を e2e/.seed.json に書き出す。
#
# 用意するデータ:
# - 倉庫2件（メイン/サブ）、ロケーション・棚
# - 商品特性（通常・容積率あり/なし、メール便、クール便。販売用商品CDとSKUは同値）
# - 状態の異なる注文（未出荷×2、引当済み、箱割り済み×2、在庫不足の未出荷×1）

require "json"

# Webhookとジョブを最初に消す。enabledなWebhookが残っていると、この後の
# 削除・作成操作で配送ジョブが積まれ、ワーカー起動時にexample.comへの
# 実HTTP送信（最大10秒タイムアウト）でバッチ完了が遅延する。
# 実行回数を重ねるほど蓄積して悪化するため、毎回ここで掃除する。
AiAnomalyExplanation.delete_all
TruckPurchaseOrder.delete_all
AiAgentRequest.delete_all
PointAdjustmentRequest.delete_all
AiOperationProposal.delete_all
AiMessage.delete_all
AiConversation.delete_all
AiWeeklyReport.delete_all
TruckCall.delete_all
TruckMileageEntry.delete_all
TruckMessage.delete_all
VehicleInspectionResult.delete_all
VehicleInspection.delete_all
VehicleInspectionItem.delete_all
DriverWorkBreak.delete_all
DriverWorkSession.delete_all
DriverMessageTemplate.delete_all
AdminMessageTemplate.delete_all
User.delete_all
RolePermission.delete_all
Role.delete_all
GoodJob::Job.delete_all
GoodJob::Execution.delete_all
GoodJob::BatchRecord.delete_all
GoodJob::ConcurrencyClaim.delete_all
GoodJob::Process.delete_all
GoodJob::Setting.delete_all
ActiveStorage::Attachment.delete_all
ActiveStorage::VariantRecord.delete_all
ActiveStorage::Blob.delete_all
WebhookDeliveryAttempt.delete_all
WebhookDelivery.delete_all
Webhook.delete_all
AuditLog.delete_all
InquiryMessage.delete_all
Inquiry.delete_all
ShortageSimulationResult.delete_all
ShortageSimulationRun.delete_all
ShipmentReturn.delete_all
ReturnReason.delete_all
ShipmentBoxItem.delete_all
ShipmentBoxInsert.delete_all
ShipmentBox.delete_all
PackingRun.delete_all
Allocation.delete_all
CustomerMailDelivery.delete_all
CustomerMailCampaign.delete_all
PaymentImportRow.delete_all
PaymentImportFile.delete_all
PaymentReceipt.delete_all
BatchRun.delete_all
SalesRecord.delete_all
PointExpiryNotice.delete_all
PointLotConsumption.delete_all
PointLot.delete_all
PointTransaction.delete_all
CardPaymentHistory.delete_all
ApplicationChoice.delete_all
TicketApplication.delete_all
Performance.delete_all
OrderPayment.delete_all
TicketIssuance.delete_all
Seat.delete_all
OrderLine.delete_all
Order.delete_all
PackingInsertSettingItem.delete_all
PackingInsertSetting.delete_all
CouponCustomer.delete_all
ProductVariantCoupon.delete_all
Coupon.delete_all
Customer.delete_all
InboundScheduleLine.delete_all
InboundSchedule.delete_all
PurchaseOrderLine.delete_all
PurchaseOrder.delete_all
SupplierPaymentNoticeLine.delete_all
SupplierPaymentNotice.delete_all
SupplierPaymentDestination.delete_all
ProductRegistry.update_all(default_supplier_id: nil)
Supplier.delete_all
DriverSession.delete_all
WarehouseArea.delete_all
AreaComponent.delete_all
Area.delete_all
VehicleTerminal.delete_all
Driver.delete_all
StocktakingLine.delete_all
Stocktaking.delete_all
StockMovement.delete_all
StockDisposal.delete_all
DisposalReason.delete_all
Stock.delete_all
ProductVariantStock.delete_all
Shelf.delete_all
Location.delete_all
ProductRegistry.delete_all
ProductVariant.delete_all
Product.delete_all
ProductPlan.delete_all
SalesUnit.delete_all
Tour.delete_all
Artist.delete_all
Venue.delete_all
Truck.delete_all
Warehouse.delete_all

# ログイン用管理者（fixtures.ts が admin@example.com / admin1234 でログインする）
admin_role = Role.admin_role
User.create!(email: "admin@example.com", name: "管理者", role: admin_role, confirmed_at: Time.current,
             password: "admin1234", password_confirmation: "admin1234")
approver_role = Role.create!(name: "E2Eポイント承認者")
approver_role.replace_permissions!("point_adjustment_requests" => %w[read update])
User.create!(email: "point-approver@example.com", name: "E2E承認者", role: approver_role,
             confirmed_at: Time.current, password: "admin1234",
             password_confirmation: "admin1234")

# 廃棄理由マスター（初期データ。廃棄画面のテストで使う）
DisposalReason.find_or_create_by!(code: "expired") { |reason| reason.name = "期限切れ" }
DisposalReason.find_or_create_by!(code: "damaged") { |reason| reason.name = "破損" }

# 返品理由マスター（初期データ。返品登録のテストで使う）
ReturnReason.find_or_create_by!(code: "defective") { |reason| reason.name = "不良品" }
ReturnReason.find_or_create_by!(code: "wrong_delivery") { |reason| reason.name = "誤配送" }
ReturnReason.find_or_create_by!(code: "transit_damage") { |reason| reason.name = "配送破損" }
ReturnReason.find_or_create_by!(code: "customer") { |reason| reason.name = "顧客都合" }

customer = Customer.create!(code: "E2E-CUS", name: "E2E顧客",
                            address: "東京都千代田区1-1-1", phone: "090-0000-0000",
                            email: "e2e-customer@example.com", point_balance: 100)
main = Warehouse.create!(code: "E2EWH", name: "E2Eメイン倉庫")
sub = Warehouse.create!(code: "E2ESUB", name: "E2Eサブ倉庫")

loc = Location.create!(code: "E2EL", name: "E2E第1ロケーション", warehouse: main)
sub_loc = Location.create!(code: "E2EL2", name: "E2Eサブロケーション", warehouse: sub)
shelf1 = Shelf.create!(location: loc, code: "001")
shelf2 = Shelf.create!(location: loc, code: "002")
sub_shelf = Shelf.create!(location: sub_loc, code: "001")
far_loc = Location.create!(code: "E2EFAR", name: "E2E出荷口遠く", warehouse: main, priority: 90)
far_shelf = Shelf.create!(location: far_loc, code: "001")
near_loc = Location.create!(code: "E2ENEAR", name: "E2E出荷口近く", warehouse: main, priority: 10)
near_shelf = Shelf.create!(location: near_loc, code: "001")

# 商品（名称のみ）＋商品特性（販売用商品CD・SKU・販売金額）＋商品戸籍を作り、特性を返す
def create_product_variant(code:, name:, category:, weight_grams:, packing_type:,
                           volume_rate: nil, mail_delivery: false, cool_delivery: false,
                           price: nil, tax_rate: 10, coupon: false, insert_item: false)
  product = Product.new(code: code, name: name)
  variant = product.product_variants.build(sales_code: code, sku: code, price: price,
                                           tax_rate: tax_rate)
  variant.build_product_registry(category: category, weight_grams: weight_grams,
                                 packing_type: packing_type, volume_rate: volume_rate,
                                 mail_delivery: mail_delivery, cool_delivery: cool_delivery,
                                 coupon: coupon, insert_item: insert_item)
  product.save!
  variant
end

p1 = create_product_variant(code: "E2E-001", name: "E2E通常商品", category: "食品",
                     weight_grams: 500, packing_type: "small", volume_rate: 20)
p2 = create_product_variant(code: "E2E-002", name: "E2Eサブ商品", category: "雑貨",
                     weight_grams: 300, packing_type: "medium")
mail_p = create_product_variant(code: "E2E-MAIL", name: "E2Eメール便商品", category: "印刷物",
                         weight_grams: 100, packing_type: "small",
                         mail_delivery: true, volume_rate: 10)
cool_p = create_product_variant(code: "E2E-COOL", name: "E2Eクール商品", category: "食品",
                         weight_grams: 800, packing_type: "medium",
                         cool_delivery: true, volume_rate: 50)
create_product_variant(code: "E2E-INSERT", name: "E2E同梱チラシ", category: "印刷物",
                       weight_grams: 1, packing_type: "small", insert_item: true)
insert_order_product = create_product_variant(code: "E2E-INSERT-ORDER",
                                             name: "E2E同梱条件対象",
                                             category: "雑貨", weight_grams: 100,
                                             packing_type: "small")

# クーポンE2E用: 価格あり商品・クーポン商品・全顧客対象の定額クーポン
priced_p = create_product_variant(code: "E2E-PRICED", name: "E2E価格あり商品", category: "食品",
                           weight_grams: 500, packing_type: "small", price: 1000, tax_rate: 10)
Stock.create!(product_variant: priced_p, shelf: shelf1, quantity: 10)
coupon_p = create_product_variant(code: "E2E-COUPON", name: "E2Eクーポン商品", category: "クーポン",
                           weight_grams: 1, packing_type: "small", price: 0, tax_rate: 10,
                           coupon: true)
e2e_coupon = Coupon.create!(code: "E2E-CPN-500", name: "E2E500円引き", discount_type: "fixed",
                            discount_value: 500, starts_on: Date.current - 1,
                            all_customers: true)
ProductVariantCoupon.create!(product_variant: coupon_p, coupon: e2e_coupon)

Stock.create!(product_variant: p1, shelf: shelf1, quantity: 30)
# 棚002は多めに置く。引当済み46個（ORD-002の40＋ORD-003の6）を差し引いても
# 引当可能が34個残り、worker-batches等が使っても余裕がある
Stock.create!(product_variant: p1, shelf: shelf2, quantity: 50)
Stock.create!(product_variant: mail_p, shelf: shelf1, quantity: 10)
Stock.create!(product_variant: cool_p, shelf: shelf2, quantity: 10)
Stock.create!(product_variant: p2, shelf: shelf2, quantity: 15)
Stock.create!(product_variant: insert_order_product, shelf: shelf1, quantity: 2)
Stock.create!(product_variant: p1, shelf: sub_shelf, quantity: 7)

def build_order(number, lines)
  order = Order.new(
    payment_method: "credit_card",
    customer: Customer.find_by!(code: "E2E-CUS"),
    order_number: number, recipient_name: "E2E太郎",
    recipient_address: "東京都千代田区1-1-1", recipient_phone: "090-0000-0000",
    delivery_date: Date.current + 13, status: "pending", carrier: "yamato"
  )
  lines.each { |variant, qty| order.order_lines.build(product_variant: variant, quantity: qty) }
  order.save!
  order
end

# 未出荷（在庫不足テスト用）: E2E-002 の在庫は15個しかないため絶対に引当できない。
# ダッシュボードの「直近の注文」（新しい順に5件）から外れるよう、注文の中で最初に作る
insufficient_order = build_order("E2E-ORD-008", [ [ p2, 999 ] ])
# 未出荷（引当テスト用）
pending_order = build_order("E2E-ORD-001", [ [ p1, 5 ] ])
# 未出荷（一括引当・バッチテスト用）
bulk_order = build_order("E2E-ORD-006", [ [ p2, 3 ] ])
# 引当済み（箱割りテスト用）: 棚001から30 + 棚002から10 の2引当になる
allocated_order = build_order("E2E-ORD-002", [ [ p1, 40 ] ])
Orders::OrderAllocator::Allocate.new(allocated_order, warehouse: main).call
# 箱割り済み（伝票・出庫テスト用）: 通常2箱 + メール便1箱 + クール便1箱 = 4箱
packed_order = build_order("E2E-ORD-003", [ [ p1, 6 ], [ mail_p, 3 ], [ cool_p, 1 ] ])
Orders::OrderAllocator::Allocate.new(packed_order, warehouse: main).call
Shipping::BoxPacker.new(packed_order.reload).call
# 箱割り済み（検品テスト用）: 1箱のみ
inspection_order = build_order("E2E-ORD-007", [ [ p2, 2 ] ])
Orders::OrderAllocator::Allocate.new(inspection_order, warehouse: main).call
Shipping::BoxPacker.new(inspection_order.reload).call
# 同梱物E2E用の独立した引当済み注文
insert_order = build_order("E2E-ORD-INSERT", [ [ insert_order_product, 1 ] ])
Orders::OrderAllocator::Allocate.new(insert_order, warehouse: main).call

# 配車E2E用: 出庫済みの箱1件と、同じ倉庫に所属する稼働中トラック
dispatch_order = build_order("E2E-ORD-DISPATCH", [ [ p1, 2 ] ])
dispatch_order.update!(delivery_date: Date.current + 45)
Orders::OrderAllocator::Allocate.new(dispatch_order, warehouse: main).call
Shipping::BoxPacker.new(dispatch_order.reload).call
dispatch_order.allocations.update_all(inspected_at: Time.current)
dispatch_box = dispatch_order.shipment_boxes.first
Shipping::BoxShipper.new(dispatch_box).call
existing_dispatch_order = build_order("E2E-ORD-DISPATCH-EXISTING", [ [ p1, 2 ] ])
existing_dispatch_order.update!(delivery_date: dispatch_order.delivery_date)
Orders::OrderAllocator::Allocate.new(existing_dispatch_order, warehouse: main).call
Shipping::BoxPacker.new(existing_dispatch_order.reload).call
existing_dispatch_order.allocations.update_all(inspected_at: Time.current)
existing_dispatch_box = existing_dispatch_order.shipment_boxes.first
Shipping::BoxShipper.new(existing_dispatch_box).call
existing_dispatch_truck = Truck.create!(
  vehicle_number: "E2E-TRUCK-EXISTING",
  registration_number: "品川 500 あ 9877",
  vehicle_type: "2t",
  capacity: 200,
  warehouse: main,
  status: "active",
  inspection_due_on: Date.current + 1.year
)
Shipping::TruckDispatch::Confirm.call(
  delivery_date: dispatch_order.delivery_date,
  assignments: [ { box_id: existing_dispatch_box.id, truck_id: existing_dispatch_truck.id, visit_order: 4 } ]
)
Truck.create!(
  vehicle_number: "E2E-TRUCK-DISPATCH",
  registration_number: "品川 500 あ 9876",
  vehicle_type: "2t",
  capacity: 200,
  warehouse: main,
  status: "active",
  inspection_due_on: Date.current + 1.year
)
fleet_area = Area.create!(
  name: "E2E東京都千代田区",
  area_components_attributes: [ { prefecture: "東京都", municipality: "千代田区" } ]
)
WarehouseArea.create!(warehouse: sub, area: fleet_area)
fleet_variant = create_product_variant(
  code: "E2E-FLEET-FORECAST", name: "E2Eトラック予測商品", category: "食品",
  weight_grams: 500, packing_type: "small", volume_rate: 100
)
fleet_order = build_order("E2E-ORD-FLEET-FORECAST", [ [ fleet_variant, 28 ] ])
fleet_order.update!(warehouse: sub)
SalesRecord.create!(
  sale_date: Date.current - 1, kind: "sale", customer: customer, order: fleet_order,
  order_line: fleet_order.order_lines.first, product_variant: fleet_variant,
  order_number: fleet_order.order_number, product_code: fleet_variant.product_code,
  product_name: fleet_variant.product_name, sales_code: fleet_variant.sales_code,
  sku: fleet_variant.sku, quantity: 28, unit_price: 100, tax_rate: 10,
  amount_excluding_tax: 2800, tax_amount: 280, amount_including_tax: 3080
)

# AI異常検知画面テスト用の決済失敗（直近7日に3件で急増として検知される）
3.times do
  pending_order.card_payment_histories.create!(
    kind: "charge", status: "failed", amount: 1000,
    message: "カードが拒否されました"
  )
end

# ポイントレポート画面テスト用の残高・ロット・台帳（顧客残高100ptと一致させる）
point_transaction = PointTransaction.create!(
  customer: customer, kind: "earned", points: 100, balance_after: 100,
  order_number: "E2E-ORD-POINTS"
)
PointLot.create!(
  customer: customer, point_transaction: point_transaction, source_kind: "earned",
  granted_points: 100, remaining_points: 100,
  expires_on: PointLot.expires_on_for(Date.current)
)

# 売上管理画面テスト用の計上済み売上（当月分。売上1件と返品マイナス1件）。
# 計上そのものの検証は RSpec（sales_recorder_spec）で担保するため、
# ここでは画面表示用に直接投入する
SalesRecord.create!(
  sale_date: Date.current, kind: "sale", customer: customer,
  order_number: "E2E-ORD-SALES", product_variant: p1,
  product_code: p1.product_code, product_name: p1.product_name,
  sales_code: p1.sales_code, sku: p1.sku,
  quantity: 2, unit_price: 1000, tax_rate: 10,
  amount_excluding_tax: 2000, tax_amount: 200, amount_including_tax: 2200
)
SalesRecord.create!(
  sale_date: Date.current, kind: "return", customer: customer,
  order_number: "E2E-ORD-SALES", product_variant: p1,
  product_code: p1.product_code, product_name: p1.product_name,
  sales_code: p1.sales_code, sku: p1.sku,
  quantity: -1, unit_price: 1000, tax_rate: 10,
  amount_excluding_tax: -1000, tax_amount: -100, amount_including_tax: -1100
)

# 請求管理画面テスト用の仕入先（締め日20日）と完了した発注（前月分）。
# 対象月を前月にして発行すると、請求期間（前々月21日〜前月20日）に
# この発注が入り、支払金額は税込2,200円になる
e2e_supplier = Supplier.create!(code: "E2E-SUP", name: "E2E仕入先", closing_day: 20)
forecast_variant = create_product_variant(
  code: "E2E-FORECAST", name: "E2E需要予測商品", category: "食品",
  weight_grams: 500, packing_type: "small", price: 500
)
forecast_variant.product_registry.update!(default_supplier: e2e_supplier)
Stock.create!(product_variant: forecast_variant, shelf: shelf1, quantity: 0)
SalesRecord.create!(
  sale_date: Date.current, kind: "sale", customer: customer,
  order_number: "E2E-ORD-FORECAST", product_variant: forecast_variant,
  product_code: forecast_variant.product_code, product_name: forecast_variant.product_name,
  sales_code: forecast_variant.sales_code, sku: forecast_variant.sku,
  quantity: 28, unit_price: 500, tax_rate: 10,
  amount_excluding_tax: 14_000, tax_amount: 1400, amount_including_tax: 15_400
)
e2e_purchase_order = PurchaseOrder.new(
  supplier: e2e_supplier, warehouse: main,
  order_date: Date.current.prev_month.beginning_of_month + 10,
  desired_delivery_date: Date.current.prev_month.beginning_of_month + 17,
  status: "completed"
)
e2e_purchase_order.purchase_order_lines.build(
  product_variant: p1, quantity: 2, unit_price: 1000, tax_rate: 10
)
e2e_purchase_order.save!

payment_import_batch = BatchRun.create!(
  kind: "payment_csv_import",
  total_count: 1,
  input: { trigger: "e2e" }
)
payment_import_file = PaymentImportFile.create!(
  object_key: "bank_transfer/e2e.csv",
  payment_method: "bank_transfer",
  batch_run: payment_import_batch
)
payment_receipt = PaymentReceipt.create!(
  unique_key: "e2e-payment-receipt",
  payment_method: "bank_transfer",
  order_number: "E2E-ORD-PAYMENT-001",
  amount: 2200,
  received_at: Time.zone.parse("2026-12-01 09:00:00")
)
Payments::ReconcileReceipt.call(receipt: payment_receipt)
payment_receipt.save!
payment_import_row = PaymentImportRow.create!(
  payment_import_file: payment_import_file,
  batch_run: payment_import_batch,
  line_number: 2,
  payment_method: "bank_transfer",
  raw_data: {},
  status: "imported",
  payment_receipt: payment_receipt
)
payment_import_batch.finish!(
  success_count: 1,
  failure_count: 0,
  details: [ { "label" => payment_import_row.label, "ok" => true, "reason" => nil,
               "row_id" => payment_import_row.id } ]
)

# AI定期レポート画面テスト用の生成済みレポート（前週分）。
# E2E環境では GEMINI_API_KEY を設定しないため、閲覧と生成不可を確認する
weekly_period_start = Date.current.beginning_of_week - 7.days
AiWeeklyReport.create!(
  period_start: weekly_period_start,
  period_end: weekly_period_start + 6.days,
  summary: "概要\n- E2E用の週次要約です\n売上\n- 売上は1,100円でした",
  metrics: {
    "sales" => { "amount_including_tax" => 1100, "amount_change_percent" => 0.0 },
    "inventory" => { "total_quantity" => 122, "low_stock_count" => 0 },
    "inquiries" => { "received_count" => 1, "completed_count" => 1 }
  },
  model: "gemini-e2e",
  generated_at: Time.current
)

agent_order = build_order("E2E-ORD-AI-001", [ [ p1, 1 ] ])
agent_order.update!(delivery_date: Date.current - 1)
stock_move_source = Stock.create!(product_variant: p1, shelf: far_shelf, quantity: 5)
AiAgentRequest.create!(
  action_type: "delivery_notice_draft",
  source_type: "Order",
  source_id: agent_order.id,
  detected_on: Date.current,
  title: "注文#{agent_order.order_number}の配送遅延通知下書き",
  body: "配送遅延をお詫びいたします。現在、配送状況を確認しております。",
  payload: {
    reason: "配送予定日（#{agent_order.delivery_date.iso8601}）を1日過ぎても" \
            "配送完了扱いではないため"
  }
)
AiAgentRequest.create!(
  action_type: "truck_purchase_order",
  source_type: "Warehouse",
  source_id: sub.id,
  detected_on: Date.current,
  title: "#{sub.label}のトラック購入申請",
  body: "車種: 2t\n台数: 1台\n所属倉庫: #{sub.label}\n" \
        "希望納車時期: #{(Date.current + 30.days).iso8601}\n" \
        "理由: 30日間のトラック過不足予測で必要2台に対して稼働車両は1台です。" \
        "倉庫間移動提案0台、発注済み0台を考慮しても1台不足するため、追加購入を申請します。",
  payload: {
    vehicle_type: "2t",
    quantity: 1,
    warehouse_id: sub.id,
    desired_delivery_on: (Date.current + 30.days).iso8601,
    period_days: 30,
    required_trucks: 2,
    active_trucks: 1,
    transfer_trucks: 0,
    ordered_trucks: 0
  }
)
AiAgentRequest.create!(
  action_type: "stock_move_application",
  source_type: "Stock",
  source_id: stock_move_source.id,
  detected_on: Date.current,
  title: "#{p1.sku_label}の在庫移動申請",
  body: "商品: #{p1.sku_label}\n移動元: #{far_shelf.full_label}\n" \
        "移動先: #{near_shelf.full_label}\n数量: #{stock_move_source.allocatable_quantity}個\n" \
        "理由: 直近90日間の純出荷量4個でA分類の商品を、出荷口に近い棚へ配置して出荷作業を効率化するため",
  payload: {
    source_stock_id: stock_move_source.id,
    destination_shelf_id: near_shelf.id,
    quantity: stock_move_source.allocatable_quantity,
    period_days: 90
  }
)

def box_payloads(order)
  order.shipment_boxes.ordered.map do |box|
    pairs = box.items.map { |item|
      [ item.allocation.qr_payload, item.allocation.stock.shelf.qr_payload ]
    }.uniq(&:first)
    {
      slip_number: box.slip_number,
      delivery_type: box.delivery_type,
      payloads: pairs.map(&:first),
      shelf_payloads: pairs.map(&:last)
    }
  end
end

seed = {
  customer_delivery_tracking: {
    order_number: existing_dispatch_order.order_number
  },
  dispatch: {
    delivery_date: dispatch_order.delivery_date.iso8601,
    slip_number: dispatch_box.slip_number,
    order_id: dispatch_order.id,
    order_number: dispatch_order.order_number
  },
  orders: {
    pending: pending_order.order_number,
    pending_bulk: bulk_order.order_number,
    insufficient: insufficient_order.order_number,
    allocated: allocated_order.order_number,
    insertion: insert_order.order_number,
    packed: packed_order.order_number,
    packed_inspection: inspection_order.order_number
  },
  boxes: {
    packed_order.order_number => box_payloads(packed_order),
    inspection_order.order_number => box_payloads(inspection_order)
  },
  # 伝票出力一覧用: 箱割り済み注文2件はそれぞれ個別箱割りなので run が1つずつできる
  packing_runs: [ packed_order, inspection_order ].map do |order|
    run = order.shipment_boxes.first.packing_run
    { id: run.id, boxes_count: run.boxes_count, orders_count: run.orders_count }
  end
}
File.write(File.expand_path(".seed.json", __dir__), JSON.generate(seed))
puts "seeded: orders=#{Order.count} boxes=#{ShipmentBox.count}"
