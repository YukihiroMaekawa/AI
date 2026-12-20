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
（`Warehouse.default`）。配送可能エリアは `warehouse_areas` で複数紐付ける。

## trucks（トラックマスター）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| vehicle_number | string | NOT NULL, UNIQUE | 車両番号。登録後の変更不可 |
| registration_number | string | NOT NULL | ナンバー |
| vehicle_type | string | NOT NULL | 車種 |
| capacity | decimal(10,2) | NOT NULL, > 0 | 積載量。梱包サイズ区分と同じ単位で入力 |
| warehouse_id | bigint | NOT NULL, FK → warehouses (RESTRICT) | 所属倉庫 |
| status | string | NOT NULL | `active`（稼働中）・`maintenance`（整備中）・`idle`（休車） |
| inspection_due_on | date | NOT NULL | 車検期限 |
| photo | Active Storage | 任意 | PNG / JPEG / GIF / WebP、5MB以下 |

写真はActive Storageで管理し、商品画像と同じ形式・サイズ制限を適用する。
トラックは倉庫に所属し、状態と所属倉庫で一覧を絞り込める。
`Truck#maximum_boxes_by_packaging_size` は梱包サイズ区分（200・100・80）の組み合わせで
積載量を最大まで使う箱数を返す。大きい区分を優先し、最大積載箱数は
`Truck#maximum_box_count` で取得できる。

トラック過不足予測はこの容量を使い、直近28日間のSKU別需要を配送エリア・倉庫の
販売実績割合で配分する。予測期間内のサイズ別箱数から1日平均積載量を求め、
保有トラックの最大積載量で割って必要台数を切り上げる。所属倉庫の変更提案は
既存の `trucks.warehouse_id` を更新するため、新しいテーブルは追加しない。

## truck_mileage_entries（トラック走行距離履歴）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| truck_id | bigint | NOT NULL, FK → trucks (RESTRICT) | 対象トラック |
| mileage_date | date | NOT NULL | 初期値または距離履歴の日付 |
| entry_type | string | NOT NULL | `initial`（初期累計）・`tracking`（位置情報から算出）・`adjustment`（手動補正） |
| distance_km | decimal(12,3) | NOT NULL | 距離。補正は正負の増減値 |
| note | text | 任意 | 手動補正理由 |

初期値はトラックごとに1件、位置情報から算出する距離はトラック・日ごとに1件とし、再反映時は同じ履歴を更新する。累計は全履歴の合計、日別・月別は初期値を除いた距離の合計で算出する。距離算出にはDynamoDBの軌跡履歴を使う。

`shipment_boxes.truck_id` と `visit_order` は、配車確定後のトラックと訪問順を記録する。
両方未設定、またはトラック設定済みで訪問順が正の整数の場合だけ有効。梱包サイズ区分は
箱の中の商品戸籍から導出し、別の箱情報として重複保存しない。

## 配送エリアと倉庫の配送可能エリア

- `areas`: 一意な名称を持つ配送エリア
- `area_components`: エリアに含める住所単位。`prefecture` は必須、`municipality` は任意。市区町村が空なら都道府県全域を表す。1つのエリアに複数の住所単位を登録できる
- `warehouse_areas`: 倉庫と配送エリアの多対多関連。同じ組み合わせは重複できず、倉庫フォームから複数選択する
- エリアを構成する都道府県・市区町村は `recipient_address` に含まれる文字列で判定する。市区町村単位の一致を都道府県全域より優先し、一致しない場合は未判定とする。判定とラベル生成はサーバー側で行う

## vehicle_terminals（車両端末マスター）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| terminal_code | string | NOT NULL, UNIQUE | アプリが端末を識別するID。登録後の変更不可 |
| password_digest | string | NOT NULL | 6桁パスワードのbcryptハッシュ。平文は保存しない |
| truck_id | bigint | NOT NULL, FK → trucks | 固定するトラック |
| created_at / updated_at | datetime | NOT NULL | |

## truck_calls（トラック通話履歴）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| user_id | bigint | 任意, FK → users（削除時NULL） | 発信した管理者 |
| vehicle_terminal_id | bigint | 任意, FK → vehicle_terminals（削除時NULL） | 着信した車両端末 |
| twilio_call_sid | string | NOT NULL, UNIQUE | Twilio通話ID |
| status | string | NOT NULL | `ringing` / `completed` / `busy` / `no-answer` / `failed` / `canceled` |
| started_at | datetime | NOT NULL | Twilioから着信Webhookを受けた時刻 |
| ended_at | datetime | 任意 | 通話完了Webhookを受けた時刻 |
| duration_seconds | integer | 任意, 0以上 | Twilioが返す通話時間 |
| created_at / updated_at | datetime | NOT NULL | |

通話録音は保存しない。履歴の作成・完了は署名検証済みTwilio Webhookで行い、監査機能キーは `trucks` とする。

## drivers（ドライバーマスター）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| driver_code | string | NOT NULL, UNIQUE | 任意に設定できるドライバーID。登録後の変更不可 |
| name | string | NOT NULL | 氏名 |
| phone | string | 任意 | 電話番号 |
| created_at / updated_at | datetime | NOT NULL | |

## driver_sessions（ドライバーアプリセッション）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| vehicle_terminal_id | bigint | NOT NULL, FK → vehicle_terminals | 認証に使った端末 |
| driver_id | bigint | NOT NULL, FK → drivers | ログインしたドライバー |
| token_digest | string | NOT NULL, UNIQUE | BearerセッションのSHA-256ダイジェスト |
| expires_at | datetime | NOT NULL | 発行から24時間後 |
| stopped | boolean | NOT NULL, default false | 端末が申告する停止状態。停止中のみフリーテキスト返信可 |
| driving_started_at | datetime | 任意 | 連続運転の開始時刻。停止・休憩でクリア |
| created_at / updated_at | datetime | NOT NULL | |

生トークンはログイン成功時に一度だけ返し、DBには保存しない。端末削除・ドライバー削除時は関連セッションも削除する。

## driver_work_sessions / driver_work_breaks（ドライバー勤務・休憩）

| テーブル | カラム | 型・制約 |
|---|---|---|
| driver_work_sessions | driver_id / vehicle_terminal_id | bigint, NOT NULL, FK |
| driver_work_sessions | started_at / ended_at | datetime, 開始必須・終了任意 |
| driver_work_breaks | driver_work_session_id | bigint, NOT NULL, FK |
| driver_work_breaks | started_at / ended_at | datetime, 開始必須・終了任意 |

ドライバーは同時に1件の勤務記録だけを持てる（終了していない勤務記録への一意部分インデックス）。勤務記録は休憩時間を差し引いた秒数で集計する。1勤務につき同時に開ける休憩は1件だけ。ドライバー・端末・勤務履歴は削除で失われないよう外部キーで保護する。

## vehicle_inspection_items / vehicle_inspections / vehicle_inspection_results（車両点検）

| テーブル | カラム | 型・制約 |
|---|---|---|
| vehicle_inspection_items | name / position / active | string / integer / boolean、名称は一意 |
| vehicle_inspections | driver_work_session_id | bigint, NOT NULL, UNIQUE, FK |
| vehicle_inspections | checked_at | datetime, NOT NULL |
| vehicle_inspection_results | vehicle_inspection_id / vehicle_inspection_item_id | bigint, NOT NULL, FK、組み合わせ UNIQUE |
| vehicle_inspection_results | item_name / passed / note | string / boolean / text、項目名は記録時点のスナップショット |

勤務記録ごとに出発前点検は1回、登録時点で有効な全項目に対する結果を保存する。過去結果の参照を保つため、点検に使われた項目の削除は制限する。勤務記録、点検、項目の変更履歴は監査ログに記録する。

## トラック位置情報（Redis / DynamoDB）

- Redis の現在位置キーは `truck_location:<truck_id>`。値は JSON で `latitude`（-90〜90）、`longitude`（-180〜180）、`recorded_at`（ISO 8601日時）を持つ。接続先は既存の `REDIS_URL`、キー接頭辞は `TRACK_LOCATION_REDIS_KEY_PREFIX` で変更できる
- DynamoDB の `truck_locations` テーブルは `truck_id`（文字列、パーティションキー）と `recorded_at`（ISO 8601 UTC文字列、ソートキー）を使う。位置属性は `latitude` と `longitude`
- DynamoDBのテーブル名・リージョン・任意のローカル接続先は `TRACK_LOCATION_DYNAMODB_TABLE`、`TRACK_LOCATION_DYNAMODB_REGION`、`TRACK_LOCATION_DYNAMODB_ENDPOINT` で設定する
- 位置情報送信・蓄積の取り込み処理は未実装。アプリから位置を送信せず、ローカルではRedis/DynamoDB Localへの登録またはテストダブルで画面の取得を確認する

## admin_message_templates / driver_message_templates（定型文）

`admin_message_templates` と `driver_message_templates` は、それぞれ管理者から送る定型文とドライバーの返信定型文を保持する。どちらも本文（500文字以内）と有効状態を持ち、管理画面の個別CRUD権限で管理する。

## truck_messages（トラック端末メッセージ）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| vehicle_terminal_id | bigint | NOT NULL, FK → vehicle_terminals | 送受信する端末 |
| driver_session_id | bigint | 任意, FK → driver_sessions | ドライバー送信時のセッション。セッション削除時はNULL |
| sender_type | string | NOT NULL | `admin` / `driver` |
| sender_name | string | NOT NULL | 送信時点の表示名 |
| message_kind | string | NOT NULL | `template` / `free_text` |
| content | text | NOT NULL | メッセージ本文（1,000文字以内） |
| created_at / updated_at | datetime | NOT NULL | |

送信時の本文を履歴へ保存するため、元の定型文を変更・削除しても過去の履歴は変わらない。停止状態は `driver_sessions.stopped` に保存し、停止中のみドライバーからフリーテキストを送れる。これは位置情報連携前の端末申告値である。

## 商品マスターの階層（ツアー → 販売単位 → 商品企画 → 商品 → 商品特性 → 商品戸籍）

- `artists`（アーティスト）と `venues`（会場）: code（UNIQUE）・name を持つ参照マスター
- `tours`（ツアー）: code（UNIQUE）・name を持つ。コードは販売単位が紐付いた後は変更・削除できない
- `sales_units`（販売単位）: tour_id・code・name に加え、sale_method（lottery / first_come）、application_starts_at / application_ends_at、draw_at、payment_deadline_at、price、target_audience、seat_type_selection_enabled を持つ。抽選実行日時も保存し、同じ販売単位の二重抽選を防ぐ。code はツアー内で一意。企画コードはツアーコードと販売単位コードを `-` で連結してサーバー側で設定する（例: `TOUR-2026-SUMMER-FC`）。商品企画が紐付いた後はコードと親ツアーを変更・削除できない
- `performances`（公演）: tour_id・venue_id・code・starts_at・ticket_capacity を持つ。code はツアー内で一意、定員は正の整数
- `ticket_applications`（チケット申込）: sales_unit_id・customer_id・quantity（1〜4）・status・payment_deadline_at・payment_reminded_at・companion_names・order_id を持つ。顧客と販売単位の組み合わせは一意。状態は applying / won / lost / paid / expired
- `application_choices`（希望明細）: ticket_application_id・performance_id・product_variant_id・priority・result・seat_type（任意）を持つ。1申込内の公演と順位は重複不可。抽選時は希望順位順に定員と申込枚数を確認し、席種指定があればその座席種別の座席数も確認して1申込に1公演だけを割り当てる
- `seats`（座席）: venue_id・seat_type・row_number・seat_number を持つ。会場・座席種別・列・番号の組み合わせは一意。正の整数の列・番号で座席を1席ずつ登録し、発券済み座席は内容変更・削除できない
- `ticket_applications.order_id` は入金確認で作成した既存の `orders` を参照する。注文明細の単価は販売単位価格、税率は選択した商品特性からスナップショットし、入金明細は `order_payments` に作成する
- 申込期間は販売単位に紐付く商品企画の販売期間内に設定する。販売単位間の期間重複は許可する。期限切れ当選は同じ販売単位で繰り上げず、失効状態として後続販売単位の定員計算から除外する
- `product_plans`（商品企画）: code（UNIQUE）・name・sales_type（standard / ticket）・artist_id・sales_unit_id・ticket_issuance_method（qr / paper / convenience_store）・sales_start_on / sales_end_on。チケット販売ではアーティスト・販売単位・発券方式が必須。販売期間外の企画に属する商品は注文登録できない（注文明細の作成時に検証。CSV取り込み・API経由も同じ）
- `products`（商品）: 商品コード・商品名、任意の商品企画と venue_id（公演会場）を持つ。チケット販売の商品には会場が必要。カテゴリ・価格・容積率・取扱フラグなどの属性は持たない
- `product_variants`（商品特性）: product_id・sales_code（販売用商品CD、UNIQUE）・sku（UNIQUE）・color（色）・size（サイズ）・ticket_type（チケット種別）・price（販売金額、税抜）・tax_rate（消費税率）。通常品は色×サイズごと、チケットは座席種別ごとに1行。注文は販売用商品CD単位、在庫・入庫・発注はSKU単位でこの行を参照する。商品画像も特性ごとに1枚持つ
- `product_registries`（商品戸籍）: product_variant_id（UNIQUE）ごとに、artist_ticket（在庫管理対象外のチケットフラグ）と通常品向けの category・weight_grams・packing_type・packaging_size（梱包サイズ区分: 80・100・200）・mail_delivery・cool_delivery・volume_rate（容積率）・low_stock_threshold・default_supplier_id・coupon・insert_item（同梱物フラグ）・hazardous（危険物）・fragile（割れ物）・subscription_delivery（定期配送可否）を持つSKU単位の属性。QRコード・コンビニ発券では物理在庫属性を空にし、紙チケットは在庫属性を設定する

QRコード・コンビニ発券のチケットは注文販売のみを行い、在庫・入庫・発注・引当・箱割り対象から除外する。紙チケットは実物の在庫を持ち、通常商品と同じ引当・箱割り・出庫で郵送する。SKUの在庫候補、在庫API、需要予測、ABC分析から除外するのは在庫管理対象外のチケットだけ。チケットフラグは業務履歴が付いた商品特性では変更できない。

例: 商品 `0001` 洋服 → 特性 `0001-1`（白100、SKU `1111`）／`0001-2`（白110、SKU `2222`）。

## artists / venues（アーティスト・会場マスター）

| テーブル | カラム | 型・制約 |
|---|---|---|
| artists | code / name | string, NOT NULL。code は UNIQUE |
| venues | code / name | string, NOT NULL。code は UNIQUE |

## tours / sales_units（ツアー・販売単位）

| テーブル | カラム | 型・制約 |
|---|---|---|
| tours | code / name | string, NOT NULL。code は UNIQUE |
| sales_units | tour_id | bigint, NOT NULL, FK → tours |
| sales_units | code / name | string, NOT NULL。tour_id + code は UNIQUE |
| sales_units | sale_method | string, NOT NULL | lottery / first_come |
| sales_units | application_starts_at / application_ends_at / draw_at / payment_deadline_at | datetime | 申込期間・抽選・入金期限。設定時は順序を検証 |
| sales_units | price | integer, > 0 | 販売単位のチケット価格（円） |
| sales_units | target_audience | string, 任意 | 販売対象の説明 |
| sales_units | seat_type_selection_enabled | boolean, NOT NULL, default false | 申込時に座席種別を指定できるか |

## performances / ticket_applications / application_choices（公演・チケット申込）

| テーブル | カラム | 型・制約 |
|---|---|---|
| performances | tour_id / venue_id | bigint, NOT NULL, FK |
| performances | code | string, NOT NULL。tour_id + code は UNIQUE |
| performances | starts_at / ticket_capacity | datetime / integer, NOT NULL。定員は > 0 |
| ticket_applications | sales_unit_id / customer_id | bigint, NOT NULL, FK。組み合わせ UNIQUE |
| ticket_applications | quantity | integer, NOT NULL、1〜4 |
| ticket_applications | status | string, NOT NULL。applying / won / lost / paid / expired |
| ticket_applications | payment_deadline_at | datetime, NOT NULL。申込時点の期限スナップショット |
| ticket_applications | order_id | bigint, 任意, FK → orders、UNIQUE |
| ticket_applications | payment_reminded_at / companion_names | datetime / text, 任意 |
| application_choices | ticket_application_id / performance_id / product_variant_id | bigint, NOT NULL, FK |
| application_choices | priority / tax_rate / result | integer / integer / string, NOT NULL。順位は正、税率は8 / 10、result は pending / won / lost |
| application_choices | seat_type | string, 任意 | 申込時の座席種別。販売単位で指定が有効な場合のみ、公演会場の登録済み種別を指定できる |

## seats（会場座席）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| venue_id | bigint | NOT NULL, FK → venues | 座席の会場 |
| seat_type | string | NOT NULL, 最大80文字 | アリーナA・スタンドAなど |
| row_number / seat_number | integer | NOT NULL, > 0 | 列・列内の番号 |
| venue_id / seat_type / row_number / seat_number | 複合 UNIQUE | | 同じ会場の同じ種別・列・番号の重複を防ぐ |

座席種別の販売可能数は登録座席からサーバー側で求める。公演の販売可能数は公演定員と会場の登録座席総数の少ない方とし、座席がない公演は当選対象にならない。発券時は公演をロックして未割当の座席を抽出し、指定種別があればその種別内、指定がなければ他の当選者向けに確保した種別別座席を避けてランダムに選ぶ。

## product_plans（商品企画）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| artist_id | bigint | 任意, FK → artists | チケット販売企画のアーティスト |
| sales_unit_id | bigint | 任意, FK → sales_units | チケット販売企画の販売単位 |
| sales_type | string | NOT NULL, 既定 standard | standard / ticket |
| ticket_issuance_method | string | 任意 | qr / paper / convenience_store。ticket では必須 |
| sales_start_on / sales_end_on | date | 任意 | 販売期間。終了日は開始日以降 |

## products（商品マスター）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| code | string | NOT NULL, UNIQUE | 商品コード。登録後の変更不可 |
| name | string | NOT NULL | 商品名 |
| product_plan_id | bigint | 任意, FK → product_plans | 商品企画。販売期間外は注文登録不可 |
| venue_id | bigint | 任意, FK → venues | 公演会場。チケット販売では必須 |
| created_at / updated_at | datetime | NOT NULL | |

## product_variants（商品特性）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| product_id | bigint | NOT NULL, FK → products | 商品 |
| sales_code | string | NOT NULL, UNIQUE | 販売用商品CD。注文登録の単位 |
| sku | string | NOT NULL, UNIQUE | SKU。在庫・入庫・発注の単位 |
| color / size | string | 任意 | 色・サイズ。同じ商品内で組み合わせ一意（両方空は除く） |
| ticket_type | string | 任意 | S席・A席・スタンディングなど。チケット販売企画の商品では必須 |
| price | integer | 任意（NULL 可）, >= 0 | 販売金額（税抜、円）。未設定の特性を含む注文は金額未確定 |
| tax_rate | integer | NOT NULL, 既定 10, 10 / 8 | 消費税率（%） |
| created_at / updated_at | datetime | NOT NULL | |

商品画像は特性ごとに Active Storage で1枚添付する（形式 PNG / JPEG / GIF / WebP、5MBまで。保存先は開発・テストがローカル、本番が GCS）。

## product_registries（商品戸籍）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| product_variant_id | bigint | NOT NULL, UNIQUE, FK → product_variants | 商品特性（SKU） |
| artist_ticket | boolean | NOT NULL, 既定 false | 在庫管理対象外のQRコード／コンビニ発券チケット。物理在庫・入庫・発注・引当・箱割りの対象外 |
| category | string | NULL 可 | 通常品のカテゴリ。チケットは未設定 |
| weight_grams | integer | NULL 可 | 通常品の重量（g）。チケットは未設定 |
| packing_type | string | NULL 可 | 通常品の梱包区分。チケットは未設定 |
| packaging_size | integer | NULL 可, 80 / 100 / 200 | 通常品の梱包サイズ区分。チケットは未設定 |
| mail_delivery / cool_delivery | boolean | NOT NULL, 既定 false | メール便／クール便フラグ。同時ON不可 |
| volume_rate | integer | 任意, 1〜100 | 容積率。箱の容量100に対する1個の割合 |
| low_stock_threshold | integer | 任意, >= 0 | 在庫下限数（SKU単位）。全倉庫合計の未引当数が下回るとアラート |
| default_supplier_id | bigint | 任意, FK → suppliers | 既定仕入先（発注時の自動補完用） |
| coupon | boolean | NOT NULL, 既定 false | クーポンフラグ。この販売用商品CDにだけクーポンを紐付けできる |
| hazardous / fragile | boolean | NOT NULL, 既定 false | 危険物／割れ物 |
| subscription_delivery | boolean | NOT NULL, 既定 false | 定期配送可否 |
| insert_item | boolean | NOT NULL, 既定 false | 同梱物設定で選択できる戸籍。在庫・容積計算の対象外 |
| created_at / updated_at | datetime | NOT NULL | |

## packing_insert_settings（同梱物設定）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| target_type | string | NOT NULL | 対象: all_orders / product / product_plan / customer |
| product_id / product_plan_id / customer_id | bigint | 任意, FK | target_type に応じて対象を1つだけ指定 |
| starts_on / ends_on | date | 任意 | 注文登録日の対象期間。両端を含む |
| created_at / updated_at | datetime | NOT NULL | |

`packing_insert_setting_items` は同梱物の product_registry_id と quantity（正の整数）を持つ。設定ごとに同じ戸籍は1件まで。対象条件・期間が注文に一致した場合、すべての設定明細の数量を合算し、箱割り結果の1箱目に保存する。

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
| product_variant_id | bigint | NOT NULL, FK → product_variants | SKU（商品特性） |
| shelf_id | bigint | NOT NULL, FK → shelves | 棚（ロケーション・倉庫は棚から決まる） |
| quantity | integer | NOT NULL, >= 0 | 在庫数 |
| allocated_quantity | integer | NOT NULL, >= 0, 既定 0 | 引当済み数（カラムで管理する） |
| lot_number | string | UNIQUE | ロット番号。作成時にシステムが自動採番する（lots.md 参照） |
| expiry_date | date | 任意 | 賞味期限。期限なしも許容する |
| expired_quantity | integer | NOT NULL, >= 0, 既定 0 | 期限切れ数。期限切れワーカーが管理する（lots.md 参照） |
| created_at / updated_at | datetime | NOT NULL | |

- UNIQUE (product_variant_id, shelf_id, expiry_date): 同じSKU × 棚 × 賞味期限（ロット）は1レコードのみ
- 引当可能数には2つの定義がある（用途が違うため分ける）:
  - `available_quantity` = 在庫数 − 引当済み数（表示用。マイナスもありうる）
  - `allocatable_quantity` = 在庫数 − 引当済み数 − 期限切れ数（引当用。0未満は0に丸める）

## product_variant_stocks（SKU × 倉庫の集計）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| product_variant_id | bigint | NOT NULL, FK → product_variants | SKU（商品特性） |
| warehouse_id | bigint | NOT NULL, FK → warehouses | 倉庫 |
| quantity | integer | NOT NULL, 既定 0 | その倉庫の総在庫数 |
| allocated_quantity | integer | NOT NULL, 既定 0 | その倉庫の総引当済み数 |
| created_at / updated_at | datetime | NOT NULL | |

- stocks（棚別在庫）から自動で再計算される派生データ。直接編集はしない

## stock_movements（在庫移動台帳）

在庫数量が変わるたびに1行記録する台帳。記録は在庫変更と同一トランザクションで
`Inventory::StockMovementRecorder` が行う。台帳導入前の移動は記録がないため、
導入後の移動から並ぶ。引当・引当取消・期限切れ数の再計算は数量そのものが
変わらないため記録しない。

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| product_variant_id | bigint | 任意, FK → product_variants（削除時 NULL） | SKU（商品特性） |
| shelf_id | bigint | 任意, FK → shelves（削除時 NULL） | 棚 |
| sku | string | NOT NULL | SKUのスナップショット |
| product_label | string | NOT NULL | 商品表示名（SKU＋商品名＋色・サイズ）のスナップショット |
| shelf_label | string | NOT NULL | 棚ラベルのスナップショット |
| lot_number | string | 任意 | ロット番号のスナップショット |
| expiry_date | date | 任意 | 賞味期限 |
| kind | string | NOT NULL | 種別（inbound 入庫 / inbound_cancellation 入庫取消 / shipment 出庫 / return_restock 返品戻し / disposal 廃棄 / transfer_out 棚移動（出） / transfer_in 棚移動（入） / registration 在庫登録 / adjustment 在庫調整 / stocktaking 棚卸し） |
| quantity_delta | integer | NOT NULL, <> 0 | 増減（正は増加、負は減少） |
| quantity_after | integer | NOT NULL, >= 0 | 変更後の在庫数 |
| reference_label | string | 任意 | 関連（入庫予定番号・伝票番号・廃棄理由など） |
| created_at / updated_at | datetime | NOT NULL | 記録日時 |

## stocktakings / stocktaking_lines（棚卸し）

倉庫単位の棚卸し。開始時点の対象倉庫の在庫を明細へスナップショットし、
実数を入力して差異（実数−帳簿数）を確認してから確定する。確定前は
在庫に触らず、確定時に差異を現在の在庫数へ同一トランザクションで反映し、
在庫移動台帳にも種別 `stocktaking` で記録する（棚卸し中の入出庫を
消さないため、実数で上書きはしない）。反映後の在庫数が引当済み数を
下回る場合・0未満になる場合は確定できない（在庫編集と同じルールで、
廃棄だけが例外）。開始後に増えた在庫行は対象に含まれない。

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| stocktakings.id | bigint | PK | |
| stocktakings.warehouse_id | bigint | NOT NULL, FK → warehouses | 対象倉庫 |
| stocktakings.status | string | NOT NULL, 既定 counting | 状態（counting 棚卸し中 / completed 確定済み / cancelled 取消済み） |
| stocktakings.completed_at / cancelled_at | datetime | 任意 | 確定・取消日時 |
| stocktaking_lines.id | bigint | PK | |
| stocktaking_lines.stocktaking_id | bigint | NOT NULL, FK → stocktakings（削除時 CASCADE） | 棚卸しヘッダー |
| stocktaking_lines.stock_id | bigint | 任意, FK → stocks（削除時 NULL） | 対象在庫行 |
| stocktaking_lines.product_variant_id / shelf_id | bigint | 任意, FK（削除時 NULL） | SKU（商品特性）・棚 |
| stocktaking_lines.sku / product_label / shelf_label | string | NOT NULL | スナップショット |
| stocktaking_lines.lot_number / expiry_date | string / date | 任意 | ロット・賞味期限のスナップショット |
| stocktaking_lines.book_quantity | integer | NOT NULL, >= 0 | 開始時点の帳簿数 |
| stocktaking_lines.allocated_quantity | integer | NOT NULL, >= 0 | 開始時点の引当済み数（表示用） |
| stocktaking_lines.counted_quantity | integer | 任意, >= 0 | 実数（未入力は NULL） |

## orders（注文ヘッダー）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| order_number | string | NOT NULL, UNIQUE | 注文番号。登録後の変更不可 |
| recipient_name | string | NOT NULL | 出荷先 氏名 |
| recipient_address | text | NOT NULL | 出荷先 住所 |
| recipient_phone | string | 任意 | 出荷先 電話番号 |
| recipient_latitude / recipient_longitude | decimal(10,7) | 任意（両方設定または両方NULL） | 配送先地図用の座標。監査ログでは記録しない |
| delivery_date | date | NOT NULL | 配送予定日（必須） |
| arrival_window_start_at / arrival_window_end_at | datetime | 任意（両方設定または両方NULL、開始 < 終了） | 配車確定後に予測する到着時間帯。2時間単位で保存し、遅延時の再計算で更新する |
| delivery_time_slot | string | 任意 | 配送希望時間（午前中、14〜16時、16〜18時、18〜20時、19〜21時） |
| carrier | string | 任意 | 配送業者（yamato: ヤマト運輸 / sagawa: 佐川急便 / japan_post: 日本郵便 / seino: 西濃運輸）。未指定時の既定は yamato |
| payment_method | string | 必須 | 支払い方法（credit_card: クレジットカード / bank_transfer: 銀行振込 / cash_on_delivery: 代金引換 / convenience_store: コンビニ決済）。NOT NULL・チェック制約付き |
| payment_status | string (enum) | NOT NULL, default: unpaid | カード決済の状態（unpaid: 未決済 / paid: 決済済み / failed: 決済失敗）。クレジットカード以外は unpaid のまま（表示は「対象外」）。チェック制約付き |
| stripe_setup_session_id | string | 任意, UNIQUE（部分） | 作成済みの Stripe Checkout（setup）Session ID。カード登録完了・支払い方法変更で破棄する |
| stripe_customer_id | string | 任意 | カード登録先の Stripe Customer ID（カード情報自体は保持しない） |
| stripe_payment_method_id | string | 任意 | 登録済みカードの Stripe PaymentMethod ID |
| card_authorized_at | datetime | 任意 | 注文時の1円与信が成功した日時（与信はすぐ取り消す） |
| stripe_payment_intent_id | string | 任意 | 決済完了時の Stripe PaymentIntent ID |
| paid_amount | integer | 任意, >= 0 | 検証済みの決済金額（円）。注文金額と一致した場合だけ記録する |
| paid_at | datetime | 任意 | 決済日時 |
| customer_id | bigint | NOT NULL, FK → customers | 顧客。登録後の変更不可 |
| used_points | integer | NOT NULL, 既定 0, >= 0 | 使用ポイント。登録時に残高から差し引き、登録後の変更不可 |
| earned_points | integer | NOT NULL, 既定 0, >= 0 | 出荷完了時に付与したポイント（税込金額×ランク別還元率） |
| points_earned_at | datetime | 任意 | ポイント付与日時（二重付与防止） |
| points_refunded_at | datetime | 任意 | 使用ポイント返還日時（二重返還防止） |
| ticket_issued_at | datetime | 任意 | QRコード／コンビニ発券の完了日時。混在注文はデジタルチケット発券と物理商品の出庫の両方が完了後に売上・ポイント計上と決済を行う。紙チケットは出庫で完了する |
| warehouse_id | bigint | FK → warehouses, 任意 | 引当した倉庫。引当時に記録し、引当取消でクリアする |
| status | string (enum) | NOT NULL, default: pending | 下表参照 |
| created_at / updated_at | datetime | NOT NULL | |

伝票番号は注文には持たせない。箱割り時に箱（shipment_boxes）ごとに採番する（詳細は stories/box-packing.md）。

## ticket_issuances（デジタルチケット発券）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| order_line_id | bigint | NOT NULL, FK → order_lines（削除時 CASCADE） | 発券対象の注文明細 |
| issuance_method | string | NOT NULL, `qr` / `convenience_store` | 発券方式 |
| ticket_code | string | NOT NULL, UNIQUE | QRコードの内容またはコンビニ発券番号。数量1枚ごとに一意のコードを発行 |
| issued_at | datetime | NOT NULL | 発券日時 |
| checked_in_at | datetime | NULL | 入場チェックイン日時。未入場はNULL |
| performance_id / seat_id | bigint | 任意, FK → performances / seats | 当選申込の発券時に割り当てた公演・座席。通常注文の発券ではNULL |
| created_at / updated_at | datetime | NOT NULL | |

紙チケットは `ticket_issuances` を作らず、在庫引当・箱割り・出庫の配送履歴で履行状態を確認する。
`performance_id` と `seat_id` は同時に設定する。performance_id + seat_id の一意インデックスで同じ公演への同一座席の二重割当を防ぎ、異なる公演では同じ会場座席を再利用できる。
QRチケットの入場済み状態は `checked_in_at` をサーバー側で記録する。同じチケットの再入場を防ぎ、公演（商品）ごとの入場者数は入場日時がある発券レコードを数える。

クレジットカード決済は一般的な流れ: 注文時にカード登録＋1円与信→取り消し、
物理商品の出庫またはチケット発券など全ての履行が完了したらバッチ（1時間ごと）で注文金額を決済する。
クレカのやり取りは card_payment_histories（kind: authorization /
authorization_cancellation / charge、status: succeeded / failed、金額・
PaymentIntent ID・失敗理由）に残し、入金データは order_payments
（注文ごとに1件、支払い方法・金額・入金日時）に**入金済みのみ**作る。
決済失敗では入金データを作らず、再決済もしない。他の支払い方法の
入金は payment_receipts へ取り込む（下記）。

### payment_receipts（外部入金データ）

| 項目 | 型 | 制約 | 説明 |
|---|---|---|---|
| unique_key | string | NOT NULL, UNIQUE | 入金元が付与する行単位の一意キー |
| payment_method | string | NOT NULL | 銀行振込・代金引換・コンビニ決済。フォルダ名から決定 |
| order_number | string | NOT NULL | 外部注文番号。注文番号をキーに照合する |
| amount | integer | NOT NULL, > 0 | 入金額（円） |
| received_at | datetime | NOT NULL | 入金日時 |
| match_status | string | NOT NULL, default: unmatched | matched / unmatched / mismatch。照合結果 |
| match_reason | string | nullable | order_not_found / already_paid / amount_mismatch / payment_method_mismatch。不一致・未照合の理由 |

### payment_import_files / payment_import_rows

`payment_import_files` はGCSオブジェクトキーを一意に記録し、最後に投入したバッチを
参照する。完了済みの同一ファイルは再投入せず、ファイル単位の失敗だけ次の定期実行で
再スケジュールする。`payment_import_rows` はバッチ・ファイル・CSV行番号、支払い方法、行の原文、
状態（pending / imported / failed）、失敗理由、登録済み入金データへの参照を保持する。
失敗行を再実行する場合も同じ行を更新し、一意キーのDB制約により重複登録を防ぐ。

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
| customers | code（UNIQUE）, name, address, phone, email, point_balance（>= 0）, point_revocation_debt（>= 0） | 顧客マスター。ポイント残高は付与・利用・返還・承認済みの手動増減・失効・付与取消でのみ増減する（直接編集しない）。point_revocation_debt は返品時の付与取消で残高が不足した未回収分で、将来の付与・返還・手動追加から相殺する |
| point_transactions | customer_id, order_id（任意）, order_number（任意）, kind（earned / redeemed / refunded / manual_increase / manual_decrease / expired / revoked / revocation_restored）, points（> 0）, balance_after, reason（任意） | ポイント台帳。注文削除後も注文番号を残す。手動増減・失効は注文に紐付かず、手動増減は理由を残す。付与・利用・返還は注文に1回だけ（部分一意インデックス）、付与取消・復元は返品箱ごとに複数行 |
| point_adjustment_requests | customer_id, requester_id, approver_id, direction（increase / decrease）, points（> 0）, reason（任意）, status（pending / approved / rejected）, decision_reason（任意）, decided_at（任意） | ポイント増減の申請。申請者と承認者は異なるユーザー。承認時のみ既存のポイント調整処理を実行し、却下時は残高を変更しない |
| point_lots | customer_id, point_transaction_id（任意）, source_kind, granted_points（> 0）, remaining_points（0〜granted_points）, expires_on | ポイントの付与単位ロット。有効期限は付与から6か月で、消費は期限の早い順（FEFO）。期限を過ぎた残りは失効する |
| point_expiry_notices | point_lot_id, notice_days（> 0）, status（queued / sent / failed）, email, sent_at, error_message | ポイント失効前通知（30日前・7日前）の送信履歴。ロット×通知タイミングで一意で、重複送信を防ぐ |
| point_lot_consumptions | point_transaction_id, point_lot_id, points（> 0） | ポイント利用時のロット消費内訳。返還時に元のロット（元の有効期限）へ戻すために記録する |
| customer_mail_campaigns | subject, body, segment_conditions（JSONB）, batch_run_id（任意） | メール通知の配信単位 |
| customer_mail_deliveries | customer_mail_campaign_id, customer_id, email, status（queued / sent / failed）, sent_at, error_message | 顧客ごとの送信履歴。同一配信で顧客は一意 |

詳細は customers-points.md と customer-mails.md を参照。

## order_lines（注文明細）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| order_id | bigint | NOT NULL, FK → orders | |
| product_variant_id | bigint | NOT NULL, FK → product_variants | 販売用商品CD（商品特性） |
| quantity | integer | NOT NULL, > 0 | 個数 |
| unit_price | integer | 任意（NULL 可）, >= 0 | 単価（税抜、円）。注文時点の販売金額のスナップショット。販売金額が未設定なら NULL |
| tax_rate | integer | 任意（NULL 可）, 10 / 8 | 消費税率（%）。単価と一緒にスナップショットする |
| coupon_id | bigint | 任意, FK → coupons（削除時 NULL 化） | 確定したクーポン。クーポン対象でない明細は NULL |
| coupon_code / coupon_discount_type / coupon_discount_value | string / string / integer | 任意 | 確定時点のクーポン番号・割引種別（fixed / percentage）・割引値のスナップショット。本体を編集しても確定済み注文は変わらない |
| coupon_discount_amount | integer | NOT NULL, 既定 0, >= 0 | この明細で確定した割引額（円）。注文の割引合計は明細の合計 |
| created_at / updated_at | datetime | NOT NULL | |

- UNIQUE (order_id, product_variant_id): 同じ販売用商品CDは1明細のみ（入力で重複したら合算する）
- 注文には明細が1件以上必要
- 金額計算は発注と共用の TaxCalculator が正（税率ごとに課税対象額を合計し、1円未満切り捨て）。
  単価未設定の明細を含む注文は金額未確定として小計・税額・合計を null とする（0円と区別する）

## allocations（引当明細）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| order_line_id | bigint | NOT NULL, FK → order_lines | 引当した注文明細 |
| stock_id | bigint | NOT NULL, FK → stocks | 引当元の在庫（SKU × 棚 × ロット） |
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
| shipment_boxes | order_id, packing_run_id, sequence, delivery_type（normal / mail / cool）, slip_number（UNIQUE）, status（packed / shipped / returned）, shipped_at, truck_id（任意）, visit_order（任意）, delivered_at（任意） | 箱割りで作られる箱。伝票番号は箱ごとに採番する。order_id は代表注文（まとめ出荷では同梱注文のうち最も小さい注文ID）で、同梱注文は箱明細→引当→注文明細で辿る。配車確定時はトラックと正の訪問順を記録し、配送完了時は時刻を記録する。梱包サイズ区分は箱明細から導出する |
| shipment_box_items | shipment_box_id, allocation_id, quantity | 箱に入る引当明細と数量。1つの引当が複数箱に分かれることもある |
| shipment_box_inserts | shipment_box_id, order_id, product_registry_id, quantity | 自動同梱の箱明細。引当・在庫・容積計算とは分離し、対象注文と戸籍・数量を箱に保存する |

詳細は stories/box-packing.md、stories/slip-export.md を参照。

## batch_runs（バッチ実行履歴）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| kind | string | NOT NULL | 種別: bulk_allocation / csv_import / inbound_csv_import / product_csv_import / box_packing / slip_export / bulk_shipping / shortage_simulation / customer_mail / card_payment_charge |
| status | string | NOT NULL, default: queued | queued / processing / completed / failed |
| total_count | integer | 任意 | 対象件数。作成時には書かず、実行時に対象を取った時点で各ジョブが書く。待機中は NULL（画面では「-」） |
| success_count / failure_count | integer | NOT NULL, 既定 0 | 成功・失敗件数 |
| details | jsonb | | 対象ごとの結果と理由 |
| input / payload | jsonb / text | | 実行パラメータ、CSV本文など |
| error_message | text | 任意 | 失敗時のエラー内容 |
| started_at / finished_at | datetime | 任意 | 開始・終了時刻 |
| created_at / updated_at | datetime | NOT NULL | |

## 入庫まわり

| テーブル | 主なカラム | 説明 |
|---|---|---|
| suppliers | code（UNIQUE）, name, address, closing_day（1〜31、31は末日） | 仕入先マスター。closing_day は請求管理（支払い通知）の締め日 |
| supplier_payment_destinations | supplier_id, currency, address, network | 仕入先の支払い先（通貨＋アドレス。networkはアドレス形式からサーバー側で判定し、一覧と登録・編集画面に表示する） |
| inbound_schedules | schedule_number（UNIQUE）, supplier_id, warehouse_id, scheduled_date, status（pending / received） | 入庫予定ヘッダー |
| inbound_schedule_lines | inbound_schedule_id, product_variant_id, quantity, shelf_id, expiry_date, received_at | 入庫予定明細。入庫確定時に棚・賞味期限・確定日時を記録する |

詳細は inbound-schedules.md を参照。

## 発注まわり

| テーブル | 主なカラム | 説明 |
|---|---|---|
| purchase_orders | order_number（UNIQUE、自動採番）, supplier_id, warehouse_id, order_date, desired_delivery_date, status（draft / ordered / completed / cancelled） | 発注ヘッダー。入庫予定とは別管理 |
| purchase_order_lines | purchase_order_id, product_variant_id, quantity, unit_price, tax_rate（10 / 8） | 発注明細。単価は税抜（円） |

詳細は purchase-orders.md を参照。

## 請求まわり（仕入先への支払い）

| テーブル | 主なカラム | 説明 |
|---|---|---|
| supplier_payment_notices | number（UNIQUE、自動採番）, supplier_id, supplier_code, supplier_name, closing_day, period_from, period_to, status（issued / cancelled）, issued_at, cancelled_at, amount_excluding_tax, tax_amount, amount_including_tax, tax_breakdown（jsonb） | 支払い通知ヘッダー。仕入先・締め日・期間・金額は発行時点のスナップショット。同じ仕入先・同じ締め日の発行済みは1件だけ（部分ユニークインデックス） |
| supplier_payment_notice_lines | supplier_payment_notice_id, purchase_order_id, purchase_order_line_id, order_number, order_date, warehouse_label, product_code, product_name, sales_code, sku, color, size, quantity, unit_price, tax_rate, amount_excluding_tax | 支払い通知明細。発注明細1件ごとのスナップショット |

詳細は billing.md を参照。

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
| webhook_deliveries | webhook_id, event, payload（jsonb）, status, attempts_count, next_attempt_at, dispatch_claimed_at, last_response_code, last_error, delivered_at | 送信予定（アウトボックス）と配送状態 |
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
| user_id / user_label | bigint / string | 任意 | 操作ユーザーと表示名のスナップショット（ユーザー削除後も読める。公開API・バッチ・Webhookはなし） |
| field_changes | jsonb | | 変更前後の値（項目ごとの [変更前, 変更後]。パスワードダイジェストは含めない） |
| details | jsonb | | バッチID・配送IDなどの付帯情報 |
| created_at / updated_at | datetime | NOT NULL | |

詳細は audit-logs.md を参照。

## クーポンまわり

| テーブル | 主なカラム | 説明 |
|---|---|---|
| coupons | code（UNIQUE、変更不可）, name, discount_type（fixed / percentage）, discount_value（> 0、定率は100以下）, starts_on, ends_on（任意。NULLは無期限）, all_customers | クーポン本体。期間は開始日〜終了日（当日を含む） |
| product_variant_coupons | product_variant_id, coupon_id（UNIQUE (product_variant_id, coupon_id)） | クーポン対象の販売用商品CDへの紐付け。同じ販売用商品CDには期間が重ならなければ複数紐付けできる |
| coupon_customers | coupon_id, customer_id（UNIQUE (coupon_id, customer_id)） | 対象顧客。全顧客対象（all_customers）でない場合は選択必須 |

- 利用済み判定は注文明細の確定クーポン（order_lines.coupon_id）で数え、1顧客1回まで。キャンセル済み注文の分は数えない
- 詳細は coupons.md を参照

## ユーザー・ロールまわり

| テーブル | 主なカラム | 説明 |
|---|---|---|
| users | email（UNIQUE、ログインID）, name, password_digest（未認証時は null）, role_id, active（既定 true）, confirmed_at, confirmation_token_digest, confirmation_sent_at, confirmation_code_digest, confirmation_code_sent_at, confirmation_code_attempts, confirmation_code_issue_count, confirmation_code_total_attempts, password_changed_at | ログインユーザー。パスワードは bcrypt でハッシュ化し、平文は保存しない。未認証・無効ユーザーはログインできない。認証トークン・確認コードはダイジェストだけを保存する |
| roles | name（UNIQUE）, admin（既定 false） | ロール。管理者ロールは1つだけ（admin の部分一意インデックス）で、全画面・全操作可・編集不可 |
| role_permissions | role_id, screen_key（UNIQUE (role_id, screen_key)）, can_read, can_create, can_update, can_destroy | カスタムロールの画面ごとの操作別権限（参照・追加・編集・削除）。参照が前提で、参照なしの後続権限は check 制約で禁止。行が無い画面は全操作不可。管理者ロールは権限行を持たず判定で常に許可する |

- 対象画面（screen_key）の正は `ScreenCatalog`（全60画面）。顧客向け配送状況は既存の注文・出庫箱・Redis現在位置を参照し、新しいテーブルは追加しない
- 詳細は authentication.md を参照

## 売上まわり

| テーブル | 主なカラム | 説明 |
|---|---|---|
| sales_records | sale_date, kind（sale / return）, customer_id, order_id（任意）, order_number, order_line_id（任意）, product_variant_id（任意）, product_code, product_name, sales_code, sku, color, size, shipment_return_id（任意）, quantity, unit_price, tax_rate, amount_excluding_tax, tax_amount, amount_including_tax | 出荷完了時に明細単位で計上し、返品は数量・金額が負数のマイナス計上。商品コード・名称・販売用商品CD・SKU・色・サイズはスナップショット。明細単位・返品単位の部分一意インデックスで二重計上を防ぐ |

詳細は sales.md を参照。

## 問い合わせ・欠品シミュレーション・AIまわり

| テーブル | 主なカラム | 説明 |
|---|---|---|
| inquiries | subject, customer_name, customer_contact（任意）, category, status（unhandled / in_progress / completed）, order_id（任意）, completed_at（任意） | 問い合わせヘッダー。注文番号で任意に紐付ける。完了日時は対応時間の集計に使う |
| inquiry_messages | inquiry_id, sender_type, body | チャット形式のやり取り。登録内容が最初のメッセージになる |
| shortage_simulation_runs | batch_run_id（UNIQUE）, trigger, orders_count, allocatable_count, inbound_covered_count, shortage_count, executed_at | 欠品シミュレーションの実行単位と判定件数 |
| shortage_simulation_results | shortage_simulation_run_id, order_id（任意）, order_number, delivery_date, status, available_date（任意）, in_time（任意）, shortages（jsonb） | 注文ごとの判定結果 |
| ai_conversations | title | AIアシスタントの会話 |
| ai_messages | ai_conversation_id, role（user / assistant）, body, error_message（任意）, tool_names（jsonb）, attachments（jsonb） | 質問・回答。使った照会ツール名とグラフ・表の添付を持つ |
| ai_operation_proposals | ai_message_id, kind, order_number, warehouse_code（任意）, summary, status（pending / executed / rejected / failed）, result_message（任意）, executed_at（任意） | AIの操作提案。ユーザーの承認後にだけ実行し、状態遷移で二重実行を防ぐ |
| ai_weekly_reports | period_start, period_end（UNIQUE (period_start, period_end)）, summary, metrics（jsonb）, model, generated_at | AI定期レポート。前週の売上・在庫・問い合わせ集計スナップショットとAI要約を保存し、同じ対象期間は1件だけ作る |
| ai_agent_requests | action_type, source_type, source_id, detected_on（action_type/source_type/source_id/detected_on UNIQUE）, title, body, payload（jsonb; 配送通知は申請理由を保持）, result_payload（jsonb）, status（pending / approved / rejected / executed / failed）, decided_by_id（任意）, decided_at（任意）, executed_at（任意）, result_message（任意） | AIエージェントの対応案。配送遅延通知はAI本文・サーバー算出理由を保持し、人の承認後にメール通知バッチを開始する |
| truck_purchase_orders | ai_agent_request_id（UNIQUE）, warehouse_id, vehicle_type, quantity（> 0）, desired_delivery_on, reason, status（ordered / registered）, registered_at（任意） | 承認済みAI申請から作成するトラック購入発注。納車後のトラックマスター登録を人が確認する |

詳細は inquiries.md、stories/shortage-simulation.md、ai-assistant.md を参照。

## リレーションと削除ルール

- order_lines.order_id は orders を、order_lines.product_variant_id は product_variants（販売用商品CD）を参照する
- stocks / inbound_schedule_lines / purchase_order_lines の product_variant_id は product_variants（SKU）を、stocks.shelf_id は shelves を参照する
- shelves.location_id は locations を、locations.warehouse_id は warehouses を参照する
- 注文明細・在庫・入庫予定・発注が存在する商品・商品特性は削除できない（画面でエラーを表示する）
- ロケーションが存在する倉庫、棚が存在するロケーション、在庫が存在する棚は削除できない
- 入庫予定・発注・支払い通知が存在する仕入先、既定仕入先に指定されている仕入先は削除できない。廃棄履歴が存在する廃棄理由、返品履歴が存在する返品理由は削除できない
- 注文・ポイント履歴／ロット・メール履歴・売上が存在する顧客は削除できない
- 注文で利用済みのクーポンは削除できない（未利用のクーポンの紐付け・対象顧客は一緒に削除される）
- ユーザーが割り当てられているロールと管理者ロールは削除できない。自分自身と最後の有効な管理者は削除できない
- 注文の削除は物理削除とする（公開APIの削除はステータスを cancelled にする論理削除）
