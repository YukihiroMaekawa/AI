# ER図

モデル（テーブル）と関連の設計書です。全体を1枚にした図と、領域ごとに分けた図の両方を載せています。

- 対象: 93テーブル、関連117件（うちFK制約116件、FK制約がなくモデルの `belongs_to` で補った関連1件）
- スキーマバージョン: `2026_12_20_230000`
- 生成方法: `db/schema.rb` のテーブル・カラム・外部キーと、モデルの `belongs_to` / `has_one` から機械的に生成しています。手書きではないので、スキーマを変えたら再生成してください。
- 再生成: リポジトリ直下で `node docs/specs/warehouse-system/generate_er_diagram.mjs` を実行します。テーブルを追加した場合は、スクリプト内の `DOMAINS` に領域を割り当ててから実行してください（割り当て漏れがあるとエラーで止まります）。

## 読み方

- 全体図はテーブルと関連の中心で、属性は主キーだけです。全体像と接続先の確認用です。
- 領域図は主要カラム付きです。主要カラムは主キー、参照カラム、コード・名称・状態・金額・数量・日付など業務上重要なものに絞り、1テーブル最大14件まで載せています。全カラムは `db/schema.rb` と [data-model.md](./data-model.md) を見てください。
- パスワード・トークン・ダイジェスト系のカラムは図に載せていません。
- 関連の記号は、親側が `||` なら必須（NOT NULL）、`|o` なら任意（NULL可）です。子側が `o{` なら複数、`o|` なら1件まで（ユニーク制約または `has_one`）です。ラベルは参照名です。
- 領域図で他領域のテーブルは、接続先が分かるよう主キーだけのスタブで出しています。

## 全体図

```mermaid
erDiagram
    active_storage_attachments {
        bigint id PK
    }
    active_storage_blobs {
        bigint id PK
    }
    active_storage_variant_records {
        bigint id PK
    }
    admin_message_templates {
        bigint id PK
    }
    ai_agent_requests {
        bigint id PK
    }
    ai_anomaly_explanations {
        bigint id PK
    }
    ai_conversations {
        bigint id PK
    }
    ai_messages {
        bigint id PK
    }
    ai_operation_proposals {
        bigint id PK
    }
    ai_weekly_reports {
        bigint id PK
    }
    allocations {
        bigint id PK
    }
    area_components {
        bigint id PK
    }
    areas {
        bigint id PK
    }
    artists {
        bigint id PK
    }
    audit_logs {
        bigint id PK
    }
    batch_runs {
        bigint id PK
    }
    card_payment_histories {
        bigint id PK
    }
    coupon_customers {
        bigint id PK
    }
    coupons {
        bigint id PK
    }
    customer_mail_campaigns {
        bigint id PK
    }
    customer_mail_deliveries {
        bigint id PK
    }
    customers {
        bigint id PK
    }
    disposal_reasons {
        bigint id PK
    }
    driver_message_templates {
        bigint id PK
    }
    driver_sessions {
        bigint id PK
    }
    drivers {
        bigint id PK
    }
    good_job_batches {
        bigint id PK
    }
    good_job_concurrency_claims {
        bigint id PK
    }
    good_job_executions {
        bigint id PK
    }
    good_job_processes {
        bigint id PK
    }
    good_job_settings {
        bigint id PK
    }
    good_jobs {
        bigint id PK
    }
    inbound_schedule_lines {
        bigint id PK
    }
    inbound_schedules {
        bigint id PK
    }
    inquiries {
        bigint id PK
    }
    inquiry_messages {
        bigint id PK
    }
    locations {
        bigint id PK
    }
    order_lines {
        bigint id PK
    }
    order_payments {
        bigint id PK
    }
    orders {
        bigint id PK
    }
    packing_insert_setting_items {
        bigint id PK
    }
    packing_insert_settings {
        bigint id PK
    }
    packing_runs {
        bigint id PK
    }
    payment_import_files {
        bigint id PK
    }
    payment_import_rows {
        bigint id PK
    }
    payment_receipts {
        bigint id PK
    }
    point_adjustment_requests {
        bigint id PK
    }
    point_expiry_notices {
        bigint id PK
    }
    point_lot_consumptions {
        bigint id PK
    }
    point_lots {
        bigint id PK
    }
    point_transactions {
        bigint id PK
    }
    product_plans {
        bigint id PK
    }
    product_registries {
        bigint id PK
    }
    product_variant_coupons {
        bigint id PK
    }
    product_variant_stocks {
        bigint id PK
    }
    product_variants {
        bigint id PK
    }
    products {
        bigint id PK
    }
    purchase_order_lines {
        bigint id PK
    }
    purchase_orders {
        bigint id PK
    }
    return_reasons {
        bigint id PK
    }
    role_permissions {
        bigint id PK
    }
    roles {
        bigint id PK
    }
    sales_records {
        bigint id PK
    }
    shelves {
        bigint id PK
    }
    shipment_box_inserts {
        bigint id PK
    }
    shipment_box_items {
        bigint id PK
    }
    shipment_boxes {
        bigint id PK
    }
    shipment_returns {
        bigint id PK
    }
    shortage_simulation_results {
        bigint id PK
    }
    shortage_simulation_runs {
        bigint id PK
    }
    stock_disposals {
        bigint id PK
    }
    stock_movements {
        bigint id PK
    }
    stocks {
        bigint id PK
    }
    stocktaking_lines {
        bigint id PK
    }
    stocktakings {
        bigint id PK
    }
    supplier_payment_destinations {
        bigint id PK
    }
    supplier_payment_notice_lines {
        bigint id PK
    }
    supplier_payment_notices {
        bigint id PK
    }
    suppliers {
        bigint id PK
    }
    ticket_issuances {
        bigint id PK
    }
    truck_calls {
        bigint id PK
    }
    truck_messages {
        bigint id PK
    }
    truck_mileage_entries {
        bigint id PK
    }
    truck_purchase_orders {
        bigint id PK
    }
    trucks {
        bigint id PK
    }
    users {
        bigint id PK
    }
    vehicle_terminals {
        bigint id PK
    }
    venues {
        bigint id PK
    }
    warehouse_areas {
        bigint id PK
    }
    warehouses {
        bigint id PK
    }
    webhook_deliveries {
        bigint id PK
    }
    webhook_delivery_attempts {
        bigint id PK
    }
    webhooks {
        bigint id PK
    }
    active_storage_blobs ||--o{ active_storage_attachments : "blob"
    active_storage_blobs ||--o{ active_storage_variant_records : "blob"
    ai_agent_requests ||--o| truck_purchase_orders : "ai_agent_request"
    ai_conversations ||--o{ ai_messages : "ai_conversation"
    ai_messages ||--o{ ai_operation_proposals : "ai_message"
    allocations ||--o{ shipment_box_items : "allocation"
    areas ||--o{ area_components : "area"
    areas ||--o{ warehouse_areas : "area"
    artists |o--o{ product_plans : "artist"
    batch_runs |o--o{ customer_mail_campaigns : "batch_run"
    batch_runs |o--o{ payment_import_files : "batch_run"
    batch_runs ||--o{ payment_import_rows : "batch_run"
    batch_runs ||--o| shortage_simulation_runs : "batch_run"
    coupons ||--o{ coupon_customers : "coupon"
    coupons |o--o{ order_lines : "coupon"
    coupons ||--o{ product_variant_coupons : "coupon"
    customer_mail_campaigns ||--o{ customer_mail_deliveries : "customer_mail_campaign"
    customers ||--o{ coupon_customers : "customer"
    customers ||--o{ customer_mail_deliveries : "customer"
    customers ||--o{ orders : "customer"
    customers |o--o{ packing_insert_settings : "customer"
    customers ||--o{ point_adjustment_requests : "customer"
    customers ||--o{ point_lots : "customer"
    customers ||--o{ point_transactions : "customer"
    customers ||--o{ sales_records : "customer"
    disposal_reasons ||--o{ stock_disposals : "disposal_reason"
    driver_sessions |o--o{ truck_messages : "driver_session"
    drivers ||--o{ driver_sessions : "driver"
    inbound_schedules ||--o{ inbound_schedule_lines : "inbound_schedule"
    inquiries ||--o{ inquiry_messages : "inquiry"
    locations ||--o{ shelves : "location"
    order_lines ||--o{ allocations : "order_line"
    order_lines |o--o{ sales_records : "order_line"
    order_lines ||--o{ ticket_issuances : "order_line"
    orders ||--o{ card_payment_histories : "order"
    orders |o--o{ inquiries : "order"
    orders ||--o{ order_lines : "order"
    orders ||--o| order_payments : "order"
    orders |o--o{ payment_receipts : "order"
    orders |o--o{ point_transactions : "order"
    orders |o--o{ sales_records : "order"
    orders ||--o{ shipment_box_inserts : "order"
    orders ||--o{ shipment_boxes : "order"
    orders |o--o{ shortage_simulation_results : "order"
    packing_insert_settings ||--o{ packing_insert_setting_items : "packing_insert_setting"
    packing_runs ||--o{ shipment_boxes : "packing_run"
    payment_import_files ||--o{ payment_import_rows : "payment_import_file"
    payment_receipts |o--o{ payment_import_rows : "payment_receipt"
    point_lots ||--o{ point_expiry_notices : "point_lot"
    point_lots ||--o{ point_lot_consumptions : "point_lot"
    point_transactions ||--o{ point_lot_consumptions : "point_transaction"
    point_transactions |o--o{ point_lots : "point_transaction"
    product_plans |o--o{ packing_insert_settings : "product_plan"
    product_plans |o--o{ products : "product_plan"
    product_registries ||--o{ packing_insert_setting_items : "product_registry"
    product_registries ||--o{ shipment_box_inserts : "product_registry"
    product_variants ||--o{ inbound_schedule_lines : "product_variant"
    product_variants ||--o{ order_lines : "product_variant"
    product_variants ||--o| product_registries : "product_variant"
    product_variants ||--o{ product_variant_coupons : "product_variant"
    product_variants ||--o{ product_variant_stocks : "product_variant"
    product_variants ||--o{ purchase_order_lines : "product_variant"
    product_variants |o--o{ sales_records : "product_variant"
    product_variants |o--o{ stock_movements : "product_variant"
    product_variants ||--o{ stocks : "product_variant"
    product_variants |o--o{ stocktaking_lines : "product_variant"
    products |o--o{ packing_insert_settings : "product"
    products ||--o{ product_variants : "product"
    purchase_order_lines |o--o{ supplier_payment_notice_lines : "purchase_order_line"
    purchase_orders ||--o{ purchase_order_lines : "purchase_order"
    purchase_orders |o--o{ supplier_payment_notice_lines : "purchase_order"
    return_reasons ||--o{ shipment_returns : "return_reason"
    roles ||--o{ role_permissions : "role"
    roles ||--o{ users : "role"
    shelves |o--o{ inbound_schedule_lines : "shelf"
    shelves ||--o{ shipment_box_items : "source_shelf"
    shelves |o--o{ stock_movements : "shelf"
    shelves ||--o{ stocks : "shelf"
    shelves |o--o{ stocktaking_lines : "shelf"
    shipment_boxes ||--o{ shipment_box_inserts : "shipment_box"
    shipment_boxes ||--o{ shipment_box_items : "shipment_box"
    shipment_boxes ||--o| shipment_returns : "shipment_box"
    shipment_returns |o--o{ sales_records : "shipment_return"
    shortage_simulation_runs ||--o{ shortage_simulation_results : "shortage_simulation_run"
    stocks ||--o{ allocations : "stock"
    stocks ||--o{ stock_disposals : "stock"
    stocks |o--o{ stocktaking_lines : "stock"
    stocktakings ||--o{ stocktaking_lines : "stocktaking"
    supplier_payment_notices ||--o{ supplier_payment_notice_lines : "supplier_payment_notice"
    suppliers ||--o{ inbound_schedules : "supplier"
    suppliers |o--o{ product_registries : "default_supplier"
    suppliers ||--o{ purchase_orders : "supplier"
    suppliers ||--o{ supplier_payment_destinations : "supplier"
    suppliers |o--o{ supplier_payment_notices : "supplier"
    trucks |o--o{ shipment_boxes : "truck"
    trucks ||--o{ truck_mileage_entries : "truck"
    trucks ||--o{ vehicle_terminals : "truck"
    users |o--o{ ai_agent_requests : "decided_by"
    users |o--o{ ai_conversations : "user"
    users ||--o{ point_adjustment_requests : "approver"
    users ||--o{ point_adjustment_requests : "requester"
    users |o--o{ truck_calls : "user"
    vehicle_terminals ||--o{ driver_sessions : "vehicle_terminal"
    vehicle_terminals |o--o{ truck_calls : "vehicle_terminal"
    vehicle_terminals ||--o{ truck_messages : "vehicle_terminal"
    venues |o--o{ products : "venue"
    warehouses ||--o{ inbound_schedules : "warehouse"
    warehouses ||--o{ locations : "warehouse"
    warehouses |o--o{ orders : "warehouse"
    warehouses ||--o{ product_variant_stocks : "warehouse"
    warehouses ||--o{ purchase_orders : "warehouse"
    warehouses ||--o{ stocktakings : "warehouse"
    warehouses ||--o{ truck_purchase_orders : "warehouse"
    warehouses ||--o{ trucks : "warehouse"
    warehouses ||--o{ warehouse_areas : "warehouse"
    webhook_deliveries ||--o{ webhook_delivery_attempts : "webhook_delivery"
    webhooks ||--o{ webhook_deliveries : "webhook"
```

## 領域ごとの図

### 商品・在庫（16テーブル）

商品企画 > 商品 > 商品特性（販売用商品CD・SKU）／商品戸籍（SKU単位の属性）と、倉庫 > ロケーション > 棚 > 在庫。

```mermaid
erDiagram
    product_plans {
        bigint id PK
        string code
        string name
        date sales_start_on "任意"
        date sales_end_on "任意"
        bigint artist_id "FK 任意"
        string sales_type
    }
    products {
        bigint id PK
        string code "任意"
        string name "任意"
        bigint product_plan_id "FK 任意"
        bigint venue_id "FK 任意"
    }
    product_variants {
        bigint id PK
        bigint product_id "FK"
        string sales_code
        integer price "任意"
        string ticket_type "任意"
    }
    product_registries {
        bigint id PK
        bigint product_variant_id "FK"
        string packing_type "任意"
        bigint default_supplier_id "FK 任意"
    }
    product_variant_stocks {
        bigint id PK
        integer quantity
        integer allocated_quantity
        bigint warehouse_id "FK"
        bigint product_variant_id "FK"
    }
    warehouses {
        bigint id PK
        string code
        string name
    }
    locations {
        bigint id PK
        string code "任意"
        string name "任意"
        bigint warehouse_id "FK"
        integer priority
    }
    shelves {
        bigint id PK
        bigint location_id "FK"
        string code "任意"
        string name "任意"
    }
    stocks {
        bigint id PK
        bigint shelf_id "FK"
        integer quantity
        integer allocated_quantity
        string lot_number "任意"
        date expiry_date "任意"
        integer expired_quantity
        bigint product_variant_id "FK"
    }
    stock_movements {
        bigint id PK
        bigint product_variant_id "FK 任意"
        bigint shelf_id "FK 任意"
        string lot_number "任意"
        date expiry_date "任意"
        string kind
    }
    stock_disposals {
        bigint id PK
        bigint stock_id "FK"
        bigint disposal_reason_id "FK"
        integer quantity
    }
    disposal_reasons {
        bigint id PK
        string code
        string name
    }
    stocktakings {
        bigint id PK
        bigint warehouse_id "FK"
        string status
        datetime completed_at "任意"
        datetime cancelled_at "任意"
    }
    stocktaking_lines {
        bigint id PK
        bigint stocktaking_id "FK"
        bigint stock_id "FK 任意"
        bigint product_variant_id "FK 任意"
        bigint shelf_id "FK 任意"
        string lot_number "任意"
        date expiry_date "任意"
        integer book_quantity
        integer allocated_quantity
        integer counted_quantity "任意"
    }
    shortage_simulation_runs {
        bigint id PK
        bigint batch_run_id "FK"
        datetime executed_at
    }
    shortage_simulation_results {
        bigint id PK
        bigint shortage_simulation_run_id "FK"
        bigint order_id "FK 任意"
        string order_number
        date delivery_date
        string status
        date available_date "任意"
    }
    artists {
        bigint id PK
    }
    batch_runs {
        bigint id PK
    }
    orders {
        bigint id PK
    }
    suppliers {
        bigint id PK
    }
    venues {
        bigint id PK
    }
    artists |o--o{ product_plans : "artist"
    batch_runs ||--o| shortage_simulation_runs : "batch_run"
    disposal_reasons ||--o{ stock_disposals : "disposal_reason"
    locations ||--o{ shelves : "location"
    orders |o--o{ shortage_simulation_results : "order"
    product_plans |o--o{ products : "product_plan"
    product_variants ||--o| product_registries : "product_variant"
    product_variants ||--o{ product_variant_stocks : "product_variant"
    product_variants |o--o{ stock_movements : "product_variant"
    product_variants ||--o{ stocks : "product_variant"
    product_variants |o--o{ stocktaking_lines : "product_variant"
    products ||--o{ product_variants : "product"
    shelves |o--o{ stock_movements : "shelf"
    shelves ||--o{ stocks : "shelf"
    shelves |o--o{ stocktaking_lines : "shelf"
    shortage_simulation_runs ||--o{ shortage_simulation_results : "shortage_simulation_run"
    stocks ||--o{ stock_disposals : "stock"
    stocks |o--o{ stocktaking_lines : "stock"
    stocktakings ||--o{ stocktaking_lines : "stocktaking"
    suppliers |o--o{ product_registries : "default_supplier"
    venues |o--o{ products : "venue"
    warehouses ||--o{ locations : "warehouse"
    warehouses ||--o{ product_variant_stocks : "warehouse"
    warehouses ||--o{ stocktakings : "warehouse"
```

### 注文・出荷・返品・入金（17テーブル）

注文登録から引当・箱割り・出庫・返品、売上計上、カード決済と入金照合まで。

```mermaid
erDiagram
    orders {
        bigint id PK
        string order_number "任意"
        string recipient_name "任意"
        date delivery_date "任意"
        string status
        bigint warehouse_id "FK 任意"
        bigint customer_id "FK"
        integer used_points
        integer earned_points
        datetime points_earned_at "任意"
        datetime points_refunded_at "任意"
        string payment_status
        integer paid_amount "任意"
        datetime paid_at "任意"
        datetime card_authorized_at "任意"
    }
    order_lines {
        bigint id PK
        bigint order_id "FK"
        integer quantity
        integer unit_price "任意"
        bigint coupon_id "FK 任意"
        string coupon_code "任意"
        string coupon_discount_type "任意"
        integer coupon_discount_amount
        bigint product_variant_id "FK"
    }
    allocations {
        bigint id PK
        bigint stock_id "FK"
        integer quantity
        datetime inspected_at "任意"
        bigint order_line_id "FK"
    }
    packing_runs {
        bigint id PK
        datetime exported_at "任意"
    }
    shipment_boxes {
        bigint id PK
        bigint order_id "FK"
        string delivery_type
        string slip_number
        string status
        datetime shipped_at "任意"
        bigint packing_run_id "FK"
        bigint truck_id "FK 任意"
        datetime delivered_at "任意"
    }
    shipment_box_items {
        bigint id PK
        bigint shipment_box_id "FK"
        bigint allocation_id "FK"
        integer quantity
        bigint source_shelf_id "FK"
        date source_expiry_date "任意"
    }
    shipment_box_inserts {
        bigint id PK
        bigint shipment_box_id "FK"
        bigint order_id "FK"
        bigint product_registry_id "FK"
        integer quantity
    }
    packing_insert_settings {
        bigint id PK
        string target_type
        bigint product_id "FK 任意"
        bigint product_plan_id "FK 任意"
        bigint customer_id "FK 任意"
        date starts_on "任意"
        date ends_on "任意"
    }
    packing_insert_setting_items {
        bigint id PK
        bigint packing_insert_setting_id "FK"
        bigint product_registry_id "FK"
        integer quantity
    }
    shipment_returns {
        bigint id PK
        bigint shipment_box_id "FK"
        bigint return_reason_id "FK"
        datetime restocked_at "任意"
    }
    return_reasons {
        bigint id PK
        string code
        string name
    }
    sales_records {
        bigint id PK
        date sale_date
        string kind
        bigint customer_id "FK"
        bigint order_id "FK 任意"
        string order_number
        bigint order_line_id "FK 任意"
        string product_code
        string product_name
        bigint shipment_return_id "FK 任意"
        integer quantity
        integer unit_price
        integer tax_amount
        bigint product_variant_id "FK 任意"
        string sales_code
    }
    card_payment_histories {
        bigint id PK
        bigint order_id "FK"
        string kind
        string status
        integer amount
    }
    order_payments {
        bigint id PK
        bigint order_id "FK"
        integer amount
        datetime received_at
    }
    payment_receipts {
        bigint id PK
        string order_number "FK"
        integer amount
        datetime received_at
        string match_status
    }
    payment_import_files {
        bigint id PK
        bigint batch_run_id "FK 任意"
    }
    payment_import_rows {
        bigint id PK
        bigint payment_import_file_id "FK"
        bigint batch_run_id "FK"
        integer line_number
        string status
        bigint payment_receipt_id "FK 任意"
    }
    batch_runs {
        bigint id PK
    }
    coupons {
        bigint id PK
    }
    customers {
        bigint id PK
    }
    product_plans {
        bigint id PK
    }
    product_registries {
        bigint id PK
    }
    product_variants {
        bigint id PK
    }
    products {
        bigint id PK
    }
    shelves {
        bigint id PK
    }
    stocks {
        bigint id PK
    }
    trucks {
        bigint id PK
    }
    warehouses {
        bigint id PK
    }
    allocations ||--o{ shipment_box_items : "allocation"
    batch_runs |o--o{ payment_import_files : "batch_run"
    batch_runs ||--o{ payment_import_rows : "batch_run"
    coupons |o--o{ order_lines : "coupon"
    customers ||--o{ orders : "customer"
    customers |o--o{ packing_insert_settings : "customer"
    customers ||--o{ sales_records : "customer"
    order_lines ||--o{ allocations : "order_line"
    order_lines |o--o{ sales_records : "order_line"
    orders ||--o{ card_payment_histories : "order"
    orders ||--o{ order_lines : "order"
    orders ||--o| order_payments : "order"
    orders |o--o{ payment_receipts : "order"
    orders |o--o{ sales_records : "order"
    orders ||--o{ shipment_box_inserts : "order"
    orders ||--o{ shipment_boxes : "order"
    packing_insert_settings ||--o{ packing_insert_setting_items : "packing_insert_setting"
    packing_runs ||--o{ shipment_boxes : "packing_run"
    payment_import_files ||--o{ payment_import_rows : "payment_import_file"
    payment_receipts |o--o{ payment_import_rows : "payment_receipt"
    product_plans |o--o{ packing_insert_settings : "product_plan"
    product_registries ||--o{ packing_insert_setting_items : "product_registry"
    product_registries ||--o{ shipment_box_inserts : "product_registry"
    product_variants ||--o{ order_lines : "product_variant"
    product_variants |o--o{ sales_records : "product_variant"
    products |o--o{ packing_insert_settings : "product"
    return_reasons ||--o{ shipment_returns : "return_reason"
    shelves ||--o{ shipment_box_items : "source_shelf"
    shipment_boxes ||--o{ shipment_box_inserts : "shipment_box"
    shipment_boxes ||--o{ shipment_box_items : "shipment_box"
    shipment_boxes ||--o| shipment_returns : "shipment_box"
    shipment_returns |o--o{ sales_records : "shipment_return"
    stocks ||--o{ allocations : "stock"
    trucks |o--o{ shipment_boxes : "truck"
    warehouses |o--o{ orders : "warehouse"
```

### 仕入・入庫・請求（8テーブル）

仕入先、発注、入庫予定、締め日ごとの支払い通知。仮想通貨の支払い先もここ。

```mermaid
erDiagram
    suppliers {
        bigint id PK
        string code
        string name
    }
    supplier_payment_destinations {
        bigint id PK
        bigint supplier_id "FK"
    }
    purchase_orders {
        bigint id PK
        string order_number
        bigint supplier_id "FK"
        bigint warehouse_id "FK"
        date order_date
        date desired_delivery_date
        string status
    }
    purchase_order_lines {
        bigint id PK
        bigint purchase_order_id "FK"
        integer quantity
        integer unit_price
        bigint product_variant_id "FK"
    }
    inbound_schedules {
        bigint id PK
        string schedule_number
        bigint supplier_id "FK"
        bigint warehouse_id "FK"
        date scheduled_date
        string status
    }
    inbound_schedule_lines {
        bigint id PK
        bigint inbound_schedule_id "FK"
        integer quantity
        bigint shelf_id "FK 任意"
        datetime received_at "任意"
        date expiry_date "任意"
        bigint product_variant_id "FK"
    }
    supplier_payment_notices {
        bigint id PK
        string number
        bigint supplier_id "FK 任意"
        string supplier_code
        string supplier_name
        string status
        datetime issued_at
        datetime cancelled_at "任意"
        integer tax_amount
    }
    supplier_payment_notice_lines {
        bigint id PK
        bigint supplier_payment_notice_id "FK"
        bigint purchase_order_id "FK 任意"
        bigint purchase_order_line_id "FK 任意"
        string order_number
        date order_date
        string product_code
        string product_name
        string sales_code
        integer quantity
        integer unit_price
    }
    product_variants {
        bigint id PK
    }
    shelves {
        bigint id PK
    }
    warehouses {
        bigint id PK
    }
    inbound_schedules ||--o{ inbound_schedule_lines : "inbound_schedule"
    product_variants ||--o{ inbound_schedule_lines : "product_variant"
    product_variants ||--o{ purchase_order_lines : "product_variant"
    purchase_order_lines |o--o{ supplier_payment_notice_lines : "purchase_order_line"
    purchase_orders ||--o{ purchase_order_lines : "purchase_order"
    purchase_orders |o--o{ supplier_payment_notice_lines : "purchase_order"
    shelves |o--o{ inbound_schedule_lines : "shelf"
    supplier_payment_notices ||--o{ supplier_payment_notice_lines : "supplier_payment_notice"
    suppliers ||--o{ inbound_schedules : "supplier"
    suppliers ||--o{ purchase_orders : "supplier"
    suppliers ||--o{ supplier_payment_destinations : "supplier"
    suppliers |o--o{ supplier_payment_notices : "supplier"
    warehouses ||--o{ inbound_schedules : "warehouse"
    warehouses ||--o{ purchase_orders : "warehouse"
```

### 配送・トラック（13テーブル）

自社配送のトラック、車両端末、ドライバー、配送エリア、定型文メッセージ、通話、走行距離。

```mermaid
erDiagram
    trucks {
        bigint id PK
        string vehicle_number
        string registration_number
        string vehicle_type
        decimal capacity
        bigint warehouse_id "FK"
        string status
        date inspection_due_on
    }
    vehicle_terminals {
        bigint id PK
        string terminal_code
        bigint truck_id "FK"
    }
    drivers {
        bigint id PK
        string driver_code
        string name
    }
    driver_sessions {
        bigint id PK
        bigint vehicle_terminal_id "FK"
        bigint driver_id "FK"
        datetime expires_at
    }
    areas {
        bigint id PK
        string name
    }
    area_components {
        bigint id PK
        bigint area_id "FK"
    }
    warehouse_areas {
        bigint id PK
        bigint warehouse_id "FK"
        bigint area_id "FK"
    }
    admin_message_templates {
        bigint id PK
    }
    driver_message_templates {
        bigint id PK
    }
    truck_messages {
        bigint id PK
        bigint vehicle_terminal_id "FK"
        bigint driver_session_id "FK 任意"
        string sender_type
        string sender_name
        string message_kind
    }
    truck_calls {
        bigint id PK
        bigint user_id "FK 任意"
        bigint vehicle_terminal_id "FK 任意"
        string status
        datetime started_at
        datetime ended_at "任意"
    }
    truck_mileage_entries {
        bigint id PK
        bigint truck_id "FK"
        date mileage_date
        string entry_type
    }
    truck_purchase_orders {
        bigint id PK
        bigint ai_agent_request_id "FK"
        bigint warehouse_id "FK"
        string vehicle_type
        integer quantity
        date desired_delivery_on
        string status
        datetime registered_at "任意"
    }
    ai_agent_requests {
        bigint id PK
    }
    users {
        bigint id PK
    }
    warehouses {
        bigint id PK
    }
    ai_agent_requests ||--o| truck_purchase_orders : "ai_agent_request"
    areas ||--o{ area_components : "area"
    areas ||--o{ warehouse_areas : "area"
    driver_sessions |o--o{ truck_messages : "driver_session"
    drivers ||--o{ driver_sessions : "driver"
    trucks ||--o{ truck_mileage_entries : "truck"
    trucks ||--o{ vehicle_terminals : "truck"
    users |o--o{ truck_calls : "user"
    vehicle_terminals ||--o{ driver_sessions : "vehicle_terminal"
    vehicle_terminals |o--o{ truck_calls : "vehicle_terminal"
    vehicle_terminals ||--o{ truck_messages : "vehicle_terminal"
    warehouses ||--o{ truck_purchase_orders : "warehouse"
    warehouses ||--o{ trucks : "warehouse"
    warehouses ||--o{ warehouse_areas : "warehouse"
```

### 顧客・ポイント・クーポン・問い合わせ（13テーブル）

顧客マスター、ポイントの付与・利用・失効、クーポン、メール通知、問い合わせ。

```mermaid
erDiagram
    customers {
        bigint id PK
        string code
        string name
        string email "任意"
    }
    point_transactions {
        bigint id PK
        bigint customer_id "FK"
        bigint order_id "FK 任意"
        string order_number "任意"
        string kind
        integer points
    }
    point_lots {
        bigint id PK
        bigint customer_id "FK"
        bigint point_transaction_id "FK 任意"
        string source_kind
        integer granted_points
        integer remaining_points
        date expires_on
    }
    point_lot_consumptions {
        bigint id PK
        bigint point_transaction_id "FK"
        bigint point_lot_id "FK"
        integer points
    }
    point_expiry_notices {
        bigint id PK
        bigint point_lot_id "FK"
        string status
        string email
        datetime sent_at "任意"
    }
    point_adjustment_requests {
        bigint id PK
        bigint customer_id "FK"
        bigint requester_id "FK"
        bigint approver_id "FK"
        string direction
        integer points
        string status
        datetime decided_at "任意"
    }
    coupons {
        bigint id PK
        string code
        string name
        string discount_type
        date starts_on
        date ends_on "任意"
    }
    coupon_customers {
        bigint id PK
        bigint coupon_id "FK"
        bigint customer_id "FK"
    }
    product_variant_coupons {
        bigint id PK
        bigint coupon_id "FK"
        bigint product_variant_id "FK"
    }
    customer_mail_campaigns {
        bigint id PK
        bigint batch_run_id "FK 任意"
    }
    customer_mail_deliveries {
        bigint id PK
        bigint customer_mail_campaign_id "FK"
        bigint customer_id "FK"
        string email
        string status
        datetime sent_at "任意"
    }
    inquiries {
        bigint id PK
        string customer_name
        string status
        bigint order_id "FK 任意"
        datetime completed_at "任意"
    }
    inquiry_messages {
        bigint id PK
        bigint inquiry_id "FK"
        string sender_type
    }
    batch_runs {
        bigint id PK
    }
    orders {
        bigint id PK
    }
    product_variants {
        bigint id PK
    }
    users {
        bigint id PK
    }
    batch_runs |o--o{ customer_mail_campaigns : "batch_run"
    coupons ||--o{ coupon_customers : "coupon"
    coupons ||--o{ product_variant_coupons : "coupon"
    customer_mail_campaigns ||--o{ customer_mail_deliveries : "customer_mail_campaign"
    customers ||--o{ coupon_customers : "customer"
    customers ||--o{ customer_mail_deliveries : "customer"
    customers ||--o{ point_adjustment_requests : "customer"
    customers ||--o{ point_lots : "customer"
    customers ||--o{ point_transactions : "customer"
    inquiries ||--o{ inquiry_messages : "inquiry"
    orders |o--o{ inquiries : "order"
    orders |o--o{ point_transactions : "order"
    point_lots ||--o{ point_expiry_notices : "point_lot"
    point_lots ||--o{ point_lot_consumptions : "point_lot"
    point_transactions ||--o{ point_lot_consumptions : "point_transaction"
    point_transactions |o--o{ point_lots : "point_transaction"
    product_variants ||--o{ product_variant_coupons : "product_variant"
    users ||--o{ point_adjustment_requests : "approver"
    users ||--o{ point_adjustment_requests : "requester"
```

### チケット・座席

アーティストと会場のマスター、発券。企画・商品・特性・戸籍は商品・在庫の領域を参照。

```mermaid
erDiagram
    artists {
        bigint id PK
        string code
        string name
    }
    venues {
        bigint id PK
        string code
        string name
    }
    seats {
        bigint id PK
        bigint venue_id FK
        string seat_type
        integer row_number
        integer seat_number
    }
    ticket_issuances {
        bigint id PK
        bigint order_line_id "FK"
        bigint performance_id "FK 任意"
        bigint seat_id "FK 任意"
        string ticket_code
        datetime issued_at
        datetime checked_in_at "任意"
    }
    order_lines {
        bigint id PK
    }
    performances {
        bigint id PK
        bigint venue_id FK
    }
    venues ||--o{ seats : "venue"
    performances ||--o{ ticket_issuances : "performance"
    seats ||--o{ ticket_issuances : "seat"
    order_lines ||--o{ ticket_issuances : "order_line"
```

### 申請・承認・AI（6テーブル）

AIエージェントの申請と人の承認、AIアシスタントの会話・操作提案・定期レポート・異常検知。

```mermaid
erDiagram
    ai_agent_requests {
        bigint id PK
        string action_type
        string source_type
        date detected_on
        string title
        string status
        datetime decided_at "任意"
        datetime executed_at "任意"
        bigint decided_by_id "FK 任意"
    }
    ai_conversations {
        bigint id PK
        string title
        bigint user_id "FK 任意"
    }
    ai_messages {
        bigint id PK
        bigint ai_conversation_id "FK"
    }
    ai_operation_proposals {
        bigint id PK
        bigint ai_message_id "FK"
        string kind
        string order_number
        string warehouse_code "任意"
        string status
        datetime executed_at "任意"
    }
    ai_weekly_reports {
        bigint id PK
        datetime generated_at
    }
    ai_anomaly_explanations {
        bigint id PK
        string kind
        date detected_on
        string title
        datetime generated_at
    }
    users {
        bigint id PK
    }
    ai_conversations ||--o{ ai_messages : "ai_conversation"
    ai_messages ||--o{ ai_operation_proposals : "ai_message"
    users |o--o{ ai_agent_requests : "decided_by"
    users |o--o{ ai_conversations : "user"
```

### 認証・権限・監査・基盤（17テーブル）

ユーザーとロール権限、監査ログ、バッチ、Webhook、Active Storage、GoodJob。

```mermaid
erDiagram
    users {
        bigint id PK
        string email
        string name
        bigint role_id "FK"
        datetime confirmed_at "任意"
        datetime confirmation_sent_at "任意"
        datetime confirmation_code_sent_at "任意"
    }
    roles {
        bigint id PK
        string name
    }
    role_permissions {
        bigint id PK
        bigint role_id "FK"
    }
    audit_logs {
        bigint id PK
        string subject_type "任意"
        integer status_code "任意"
    }
    batch_runs {
        bigint id PK
        string kind
        string status
        datetime started_at "任意"
        datetime finished_at "任意"
    }
    webhooks {
        bigint id PK
        string name
    }
    webhook_deliveries {
        bigint id PK
        bigint webhook_id "FK"
        string status
        integer last_response_code "任意"
        datetime last_attempted_at "任意"
        datetime next_attempt_at "任意"
        datetime delivered_at "任意"
        datetime dispatch_claimed_at "任意"
    }
    webhook_delivery_attempts {
        bigint id PK
        bigint webhook_delivery_id "FK"
        integer attempt_number
        integer response_code "任意"
    }
    active_storage_blobs {
        bigint id PK
        string content_type "任意"
        string service_name
    }
    active_storage_attachments {
        bigint id PK
        string name
        string record_type
        bigint blob_id "FK"
    }
    active_storage_variant_records {
        bigint id PK
        bigint blob_id "FK"
    }
    good_jobs {
        bigint id PK
        text queue_name "任意"
        integer priority "任意"
        datetime scheduled_at "任意"
        datetime performed_at "任意"
        datetime finished_at "任意"
        datetime cron_at "任意"
        datetime locked_at "任意"
        integer lock_type "任意"
    }
    good_job_batches {
        bigint id PK
        text callback_queue_name "任意"
        integer callback_priority "任意"
        datetime enqueued_at "任意"
        datetime discarded_at "任意"
        datetime finished_at "任意"
        datetime jobs_finished_at "任意"
    }
    good_job_executions {
        bigint id PK
        text queue_name "任意"
        datetime scheduled_at "任意"
        datetime finished_at "任意"
    }
    good_job_processes {
        bigint id PK
        jsonb state "任意"
        integer lock_type "任意"
    }
    good_job_settings {
        bigint id PK
    }
    good_job_concurrency_claims {
        bigint id PK
        integer state
    }
    active_storage_blobs ||--o{ active_storage_attachments : "blob"
    active_storage_blobs ||--o{ active_storage_variant_records : "blob"
    roles ||--o{ role_permissions : "role"
    roles ||--o{ users : "role"
    webhook_deliveries ||--o{ webhook_delivery_attempts : "webhook_delivery"
    webhooks ||--o{ webhook_deliveries : "webhook"
```

## 図に含めていない参照

次の `_id` カラムは、ポリモーフィック参照・外部サービスのID・GoodJob内部の参照のため、関連として図に引いていません。

- `active_storage_attachments.record_id`
- `ai_agent_requests.source_id`
- `audit_logs.subject_id`
- `audit_logs.user_id`
- `card_payment_histories.stripe_payment_intent_id`
- `good_job_concurrency_claims.job_id`
- `good_job_concurrency_claims.locked_by_id`
- `good_job_executions.active_job_id`
- `good_job_executions.process_id`
- `good_jobs.active_job_id`
- `good_jobs.retried_good_job_id`
- `good_jobs.batch_id`
- `good_jobs.batch_callback_id`
- `good_jobs.locked_by_id`
- `order_payments.stripe_payment_intent_id`
- `orders.stripe_setup_session_id`
- `orders.stripe_payment_intent_id`
- `orders.stripe_customer_id`
- `orders.stripe_payment_method_id`
