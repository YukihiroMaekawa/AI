# データモデル

主要テーブルの概要です。各機能の詳細なモデル仕様は個別の仕様書
（inbound-schedules.md、lots.md、webhooks.md、audit-logs.md など）を参照してください。

## warehouses（倉庫マスター）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| code | string | NOT NULL, UNIQUE | 倉庫コード。登録後の変更不可 |
| name | string | NOT NULL | 名称 |
| created_at / updated_at | datetime | NOT NULL | |

階層は「倉庫 > ロケーション > 棚 > 在庫」。既定の倉庫はコード順の先頭
（`Warehouse.default`）。

## products（商品マスター）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| code | string | NOT NULL, UNIQUE | 商品コード（SKU）。登録後の変更不可 |
| name | string | NOT NULL | 商品名 |
| category | string | NOT NULL | 属性: カテゴリ（例: 食品、日用品、電化製品） |
| weight_grams | integer | NOT NULL, > 0 | 重量（g単位の整数） |
| packing_type | string (enum) | NOT NULL | 梱包区分。下表参照 |
| mail_delivery | boolean | NOT NULL, 既定 false | メール便フラグ（記録用。箱割りでは配送種別の判定に使う） |
| cool_delivery | boolean | NOT NULL, 既定 false | クール便フラグ（記録用。箱割りでは配送種別の判定に使う） |
| fragile | boolean | NOT NULL, 既定 false | 割れ物フラグ（伝票表示のみ。同梱ルールには影響しない） |
| hazardous | boolean | NOT NULL, 既定 false | 危険物フラグ（箱割りで通常品と同梱せず、危険物同士だけで箱を作る） |
| volume_rate | integer | 任意（NULL 可）, 1〜100 | 容積率。箱の容量100に対する1個の割合。未設定なら容積を消費しない |
| low_stock_threshold | integer | 任意（NULL 可）, >= 0 | 在庫下限数。全倉庫合計の未引当数（在庫数 − 引当済み数。期限切れ分を含む）がこの数を下回ると在庫アラート。未設定ならアラート対象外 |
| price | integer | 任意（NULL 可）, >= 0 | 販売価格（税抜、円）。未設定の商品を含む注文は金額未確定 |
| tax_rate | integer | NOT NULL, 既定 10, 10 / 8 | 消費税率（%） |
| created_at / updated_at | datetime | NOT NULL | |

### packing_type（梱包区分）

| 値 | 表示 |
|---|---|
| small | 小箱 |
| medium | 中箱 |
| large | 大箱 |
| fragile | 壊れ物（専用梱包） |

## locations（ロケーションマスター）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| warehouse_id | bigint | NOT NULL, FK → warehouses | 所属倉庫 |
| code | string | NOT NULL, UNIQUE (warehouse_id, code) | ロケーションコード（例: A001）。同じ倉庫の中で一意 |
| name | string | NOT NULL | 名称（例: 常温エリア） |
| priority | integer | NOT NULL, DEFAULT 100 | 優先順位（出荷口からの近さ。小さいほど近い。ABC分析の移動提案に使う） |
| created_at / updated_at | datetime | NOT NULL | |

## shelves（棚マスター）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| location_id | bigint | NOT NULL, FK → locations | 所属ロケーション |
| code | string | NOT NULL, UNIQUE (location_id, code) | 棚コード（例: 001） |
| name | string | 任意 | 名称（例: 上段） |
| created_at / updated_at | datetime | NOT NULL | |

## stocks（在庫）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| product_id | bigint | NOT NULL, FK → products | 商品 |
| shelf_id | bigint | NOT NULL, FK → shelves | 棚（ロケーション・倉庫は棚から決まる） |
| quantity | integer | NOT NULL, >= 0 | 在庫数 |
| allocated_quantity | integer | NOT NULL, >= 0, 既定 0 | 引当済み数（カラムで管理する） |
| lot_number | string | UNIQUE | ロット番号。作成時にシステムが自動採番する（lots.md 参照） |
| expiry_date | date | 任意 | 賞味期限。期限なしも許容する |
| expired_quantity | integer | NOT NULL, >= 0, 既定 0 | 期限切れ数。期限切れワーカーが管理する（lots.md 参照） |
| created_at / updated_at | datetime | NOT NULL | |

- UNIQUE (product_id, shelf_id, expiry_date): 同じ商品 × 棚 × 賞味期限（ロット）は1レコードのみ
- 引当可能数には2つの定義がある（用途が違うため分ける）:
  - `available_quantity` = 在庫数 − 引当済み数（表示用。マイナスもありうる）
  - `allocatable_quantity` = 在庫数 − 引当済み数 − 期限切れ数（引当用。0未満は0に丸める）

## product_stocks（商品 × 倉庫の集計）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| product_id | bigint | NOT NULL, FK → products | 商品 |
| warehouse_id | bigint | NOT NULL, FK → warehouses | 倉庫 |
| quantity | integer | NOT NULL, 既定 0 | その倉庫の総在庫数 |
| allocated_quantity | integer | NOT NULL, 既定 0 | その倉庫の総引当済み数 |
| created_at / updated_at | datetime | NOT NULL | |

- stocks（棚別在庫）から自動で再計算される派生データ。直接編集はしない

## orders（注文ヘッダー）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| order_number | string | NOT NULL, UNIQUE | 注文番号。登録後の変更不可 |
| recipient_name | string | NOT NULL | 出荷先 氏名 |
| recipient_address | text | NOT NULL | 出荷先 住所 |
| recipient_phone | string | 任意 | 出荷先 電話番号 |
| delivery_date | date | NOT NULL | 配送予定日（必須） |
| carrier | string | 任意 | 配送業者（yamato: ヤマト運輸 / sagawa: 佐川急便 / japan_post: 日本郵便 / seino: 西濃運輸）。未指定時の既定は yamato |
| customer_id | bigint | NOT NULL, FK → customers | 顧客。登録後の変更不可 |
| used_points | integer | NOT NULL, 既定 0, >= 0 | 使用ポイント。登録時に残高から差し引き、登録後の変更不可 |
| earned_points | integer | NOT NULL, 既定 0, >= 0 | 出荷完了時に付与したポイント（税込金額×ランク別還元率） |
| points_earned_at | datetime | 任意 | ポイント付与日時（二重付与防止） |
| points_refunded_at | datetime | 任意 | 使用ポイント返還日時（二重返還防止） |
| warehouse_id | bigint | FK → warehouses, 任意 | 引当した倉庫。引当時に記録し、引当取消でクリアする |
| status | string (enum) | NOT NULL, default: pending | 下表参照 |
| created_at / updated_at | datetime | NOT NULL | |

伝票番号は注文には持たせない。箱割り時に箱（shipment_boxes）ごとに採番する（詳細は stories/box-packing.md）。

### status（注文ステータス）

| 値 | 表示 |
|---|---|
| pending | 未出荷 |
| allocated | 引当済 |
| packed | 箱割り済 |
| partially_shipped | 一部出荷済み（未出庫の箱と出庫済み・返品済みの箱が混在） |
| shipped | 出荷済 |
| partially_returned | 一部返品（全箱出庫完了後、一部の箱が返品済） |
| fully_returned | 全返品（全ての箱が返品済） |
| cancelled | キャンセル |

## 顧客・ポイントまわり

| テーブル | 主なカラム | 説明 |
|---|---|---|
| customers | code（UNIQUE）, name, address, phone, email, point_balance（>= 0） | 顧客マスター。ポイント残高は注文処理でのみ増減する |
| point_transactions | customer_id, order_id（任意）, order_number, kind（earned / redeemed / refunded）, points（> 0）, balance_after | ポイント台帳。注文削除後も注文番号を残す |

| customer_mail_campaigns | subject, body, segment_conditions（JSONB）, batch_run_id（任意） | メール通知の配信単位 |
| customer_mail_deliveries | customer_mail_campaign_id, customer_id, email, status（queued / sent / failed）, sent_at, error_message | 顧客ごとの送信履歴。同一配信で顧客は一意 |

詳細は customers-points.md と customer-mails.md を参照。

## order_lines（注文明細）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| order_id | bigint | NOT NULL, FK → orders | |
| product_id | bigint | NOT NULL, FK → products | 商品 |
| quantity | integer | NOT NULL, > 0 | 個数 |
| unit_price | integer | 任意（NULL 可）, >= 0 | 単価（税抜、円）。注文時点の商品価格のスナップショット。商品価格が未設定なら NULL |
| tax_rate | integer | 任意（NULL 可）, 10 / 8 | 消費税率（%）。単価と一緒にスナップショットする |
| created_at / updated_at | datetime | NOT NULL | |

- UNIQUE (order_id, product_id): 同じ商品は1明細のみ（入力で重複したら合算する）
- 注文には明細が1件以上必要
- 金額計算は発注と共用の TaxCalculator が正（税率ごとに課税対象額を合計し、1円未満切り捨て）。
  単価未設定の明細を含む注文は金額未確定として小計・税額・合計を null とする（0円と区別する）

## allocations（引当明細）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| order_line_id | bigint | NOT NULL, FK → order_lines | 引当した注文明細 |
| stock_id | bigint | NOT NULL, FK → stocks | 引当元の在庫（商品 × 棚 × ロット） |
| quantity | integer | NOT NULL, > 0 | 引当数量 |
| inspected_at | datetime | 任意 | 検品済みになった日時（未検品はNULL） |
| created_at / updated_at | datetime | NOT NULL | |

- UNIQUE (order_line_id, stock_id): 同じ明細 × 在庫は1レコードのみ
- 引当では stocks.quantity は変えず、stocks.allocated_quantity を増やす。在庫を減らすのは出庫処理（箱単位）
- 引当取消では allocations を削除する。出庫では削除せず履歴として残す

## shipment_boxes（箱＝伝票） / shipment_box_items（箱明細）

| テーブル | 主なカラム | 説明 |
|---|---|---|
| packing_runs | id（= 箱割り番号）, exported_at | 箱割りの実行単位。伝票出力済みなら exported_at が入る |
| shipment_boxes | order_id, packing_run_id, sequence, delivery_type（normal / mail / cool）, slip_number（UNIQUE）, status（packed / shipped / returned）, shipped_at | 箱割りで作られる箱。伝票番号は箱ごとに採番する。order_id は代表注文（まとめ出荷では同梱注文のうち最も小さい注文ID）で、同梱注文は箱明細→引当→注文明細で辿る |
| shipment_box_items | shipment_box_id, allocation_id, quantity | 箱に入る引当明細と数量。1つの引当が複数箱に分かれることもある |

詳細は stories/box-packing.md、stories/slip-export.md を参照。

## batch_runs（バッチ実行履歴）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| kind | string | NOT NULL | 種別: bulk_allocation / csv_import / box_packing / slip_export / inbound_csv_import / bulk_shipping |
| status | string | NOT NULL, default: queued | queued / processing / completed / failed |
| total_count / success_count / failure_count | integer | NOT NULL, 既定 0 | 件数 |
| details | jsonb | | 対象ごとの結果と理由 |
| input / payload | jsonb / text | | 実行パラメータ、CSV本文など |
| started_at / finished_at | datetime | 任意 | 開始・終了時刻 |
| created_at / updated_at | datetime | NOT NULL | |

## 入庫まわり

| テーブル | 主なカラム | 説明 |
|---|---|---|
| suppliers | code（UNIQUE）, name, address | 仕入先マスター |
| inbound_schedules | schedule_number（UNIQUE）, supplier_id, warehouse_id, scheduled_date, status（pending / received） | 入庫予定ヘッダー |
| inbound_schedule_lines | inbound_schedule_id, product_id, quantity, shelf_id, expiry_date, received_at | 入庫予定明細。入庫確定時に棚・賞味期限・確定日時を記録する |

詳細は inbound-schedules.md を参照。

## 発注まわり

| テーブル | 主なカラム | 説明 |
|---|---|---|
| purchase_orders | order_number（UNIQUE、自動採番）, supplier_id, warehouse_id, order_date, desired_delivery_date, status（draft / ordered / completed / cancelled） | 発注ヘッダー。入庫予定とは別管理 |
| purchase_order_lines | purchase_order_id, product_id, quantity, unit_price, tax_rate（10 / 8） | 発注明細。単価は税抜（円） |
| products.default_supplier_id | bigint, FK → suppliers, NULL可 | 商品の既定仕入先（発注時の自動補完用） |

詳細は purchase-orders.md を参照。

## 廃棄まわり

| テーブル | 主なカラム | 説明 |
|---|---|---|
| disposal_reasons | code（UNIQUE）, name | 廃棄理由マスター。コード `expired` が「期限切れ」 |
| stock_disposals | stock_id, disposal_reason_id, quantity | 廃棄履歴 |

詳細は lots.md を参照。

## 返品まわり

| テーブル | 主なカラム | 説明 |
|---|---|---|
| return_reasons | code（UNIQUE）, name | 返品理由マスター。初期データは不良品・誤配送・配送破損・顧客都合 |
| shipment_returns | shipment_box_id（UNIQUE）, return_reason_id, restocked_at | 返品履歴。出荷済みの箱単位で1件まで。登録時点では在庫を変更せず、在庫戻しで元の棚・ロットへ戻す（箱・注文のステータスは連動する） |
| shipment_box_items | shipment_box_id, allocation_id, quantity, source_shelf_id, source_expiry_date | 箱の中身。source_* は箱割り時点の引当元（元の棚・賞味期限）のスナップショットで、返品の在庫戻しの戻し先特定に使う |

詳細は returns.md を参照。

## Webhook まわり

| テーブル | 主なカラム | 説明 |
|---|---|---|
| webhooks | name, url, secret, enabled, events（jsonb） | 通知先と購読イベント |
| webhook_deliveries | webhook_id, event, payload（jsonb）, status, attempts_count, last_response_code, last_error, delivered_at | 配送レコード |
| webhook_delivery_attempts | webhook_delivery_id, attempt_number, response_code, error_message, succeeded | 試行ごとの記録 |

詳細は webhooks.md を参照。

## audit_logs（監査ログ）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| channel | string | NOT NULL | 経路: screen / api / batch / webhook |
| feature | string | NOT NULL | 機能（カタログは AuditLog が正） |
| action | string | NOT NULL | 操作（カタログは AuditLog が正） |
| subject_type / subject_id / subject_label | string / bigint / string | 任意 | 対象レコードと表示名のスナップショット |
| ip_address | string | 任意 | リクエスト時の送信元IP（バッチ・Webhookはなし） |
| http_method / path | string | 任意 | リクエスト情報 |
| result | string | NOT NULL | success / failure |
| status_code | integer | 任意 | HTTPステータスコード（リクエスト行のみ） |
| field_changes | jsonb | | 変更前後の値（項目ごとの [変更前, 変更後]） |
| details | jsonb | | バッチID・配送IDなどの付帯情報 |
| created_at / updated_at | datetime | NOT NULL | |

詳細は audit-logs.md を参照。

## リレーションと削除ルール

- order_lines.order_id は orders を、order_lines.product_id は products を参照する
- stocks.product_id は products を、stocks.shelf_id は shelves を参照する
- shelves.location_id は locations を、locations.warehouse_id は warehouses を参照する
- 注文明細または在庫が存在する商品は削除できない（画面でエラーを表示する）
- ロケーションが存在する倉庫、棚が存在するロケーション、在庫が存在する棚は削除できない
- 入庫予定が存在する仕入先は削除できない。廃棄履歴が存在する廃棄理由、返品履歴が存在する返品理由は削除できない
- 注文の削除は物理削除とする（公開APIの削除はステータスを cancelled にする論理削除）
