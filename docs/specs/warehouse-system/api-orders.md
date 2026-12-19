# 注文API仕様（外部システム連携）

外部システム（EC・基幹システムなど）から画面を介さずに注文を登録・参照・
更新・削除（キャンセル）し、在庫引当の依頼・取消を行うための Public な JSON API。
既存のCSV取り込みが「一括・手動」なのに対し、APIは「1件ずつ・リアルタイム連携」
の位置づけとする。

- ベースパス: `/api/v1`
- 識別子は内部IDではなく **注文番号** を使う
- 箱割り・伝票・出庫などの後工程はAPIの対象外（画面/バッチで処理する）
- 注文の登録・変更・引当・出庫などの業務イベントは Webhook で外部へ通知される
  （詳細は [webhooks.md](./webhooks.md)）

## 認証

- 全エンドポイントで API キーが必須。
  `Authorization: Bearer <APIキー>` ヘッダーで送る
- 許可キーは環境変数 `ORDER_API_KEYS`（カンマ区切りで複数指定可）から読む
- **キーが未設定・空の環境では全リクエストを 401 にする**（fail-closed）
- キーの照合はダイジェスト同士の定数時間比較で行う
- 認証失敗時は `401` と JSON エラーを返す

## レート制限

- 全エンドポイント共通で、**APIキーごとに1分あたり 300 リクエスト**まで
  （固定ウィンドウ方式。カウントは Redis で持ち、接続先は環境変数
  `REDIS_URL`、既定 `redis://localhost:6379/0`）
- 制限値は環境変数 `API_RATE_LIMIT_PER_MINUTE` で変更できる
- 数えるのは認証を通過したリクエストのみ（401 は対象外）
- 超過時は `429` と JSON エラーを返し、`Retry-After` ヘッダーに
  ウィンドウの残り秒数を付ける
- Redis 障害時は制限をスキップしてリクエストを通す（fail-open。
  レート制限で API 全体を止めないため）

### 設定方法（開発環境での試し方）

```bash
export ORDER_API_KEYS="dev-key-1,dev-key-2"
bin/dev  # または bin/rails server

curl -X POST http://localhost:3000/api/v1/orders \
  -H "Authorization: Bearer dev-key-1" \
  -H "Content-Type: application/json" \
  -d '{"order_number":"EXT-2026-001","recipient_name":"山田太郎",
       "recipient_address":"東京都千代田区1-1-1","delivery_date":"2026-12-20",
       "customer_code":"CUS-001","used_points":10,
       "lines":[{"sales_code":"SKU-001","quantity":2}]}'
```

## エンドポイント

| 操作 | メソッドとパス | 成功時のステータス |
|---|---|---|
| 登録 | POST /api/v1/orders | 201 |
| 参照 | GET /api/v1/orders/:order_number | 200 |
| 更新 | PATCH /api/v1/orders/:order_number | 200 |
| 削除（キャンセル） | DELETE /api/v1/orders/:order_number | 200 |
| 引当依頼 | POST /api/v1/orders/:order_number/allocations | 201 |
| 引当取消 | DELETE /api/v1/orders/:order_number/allocations | 200 |

## リクエスト形式（登録・更新共通）

ボディはフラットな JSON オブジェクト（ラッパーキーなし）。

| 項目 | 必須 | 説明 |
|---|---|---|
| order_number | 登録時のみ ○ | 注文番号（一意）。更新では変更不可（URLの値が正で、ボディの値は無視する） |
| recipient_name | ○ | お届け先 氏名 |
| recipient_address | ○ | お届け先 住所 |
| recipient_phone | | お届け先 電話番号 |
| recipient_latitude / recipient_longitude | | 配送先の地図用座標（緯度-90〜90、経度-180〜180。両方または両方未指定） |
| carrier | | 配送業者（yamato / sagawa / japan_post / seino）。空または未指定なら yamato（ヤマト運輸） |
| payment_method | 登録時 ○ | 支払い方法（credit_card: クレジットカード / bank_transfer: 銀行振込 / cash_on_delivery: 代金引換 / convenience_store: コンビニ決済）。必須で、登録時の空・未指定と、更新時の空指定は422。クレジットカードは注文時に画面でカード登録（1円与信→取り消し）し、出庫後にバッチ決済する。APIからはカード登録・決済を開始できない |
| delivery_date | ○ | 配送予定日（YYYY-MM-DD）。注文モデル共通の規則として必須（画面・CSVと同一） |
| delivery_time_slot | | 配送希望時間（morning / 14_16 / 16_18 / 18_20 / 19_21。未指定は配送希望なし） |
| customer_code | 登録時 ○ | 顧客コード（顧客マスターに存在すること）。登録後は変更不可 |
| used_points | | 使用ポイント（0以上の整数、未指定は0）。1pt = 1円の割引として注文合計から引く。使えるのは顧客残高と注文金額（クーポン割引後）の小さい方までで、超えると422。販売金額未設定の明細を含む注文では使えない。登録時に顧客残高から差し引く。未出荷の間は更新で変更でき、差分だけを追加利用／返還する（引当済み以降は変更不可） |
| lines | ○ | 明細の配列。1件以上必要 |
| lines[].sales_code | ○ | 販売用商品CD（商品特性に存在すること） |
| lines[].quantity | ○ | 個数（1以上の整数） |

- 明細の商品は **販売用商品CD** で解決する。存在しないコードがある場合は
  登録・更新を行わず、どの明細が原因かを特定できる形で 422 を返す
- 同じ販売用商品CDが複数行ある場合は合算して1明細にする（画面・CSVと同じ規則）
- 登録時のステータスは常に pending（未出荷）。ボディで status は指定できない
- 更新（PATCH）は **送られた項目だけ** を更新する。
  lines を送った場合のみ明細を全差し替えし、送らない場合は明細を維持する

## レスポンス形式

成功時は注文の JSON 表現を返す。

```json
{
  "order_number": "EXT-2026-001",
  "status": "pending",
  "recipient_name": "山田太郎",
  "recipient_address": "東京都千代田区1-1-1",
  "recipient_phone": "090-0000-0000",
  "recipient_latitude": 35.681236,
  "recipient_longitude": 139.767125,
  "carrier": "yamato",
  "payment_method": "credit_card",
  "payment_status": "unpaid",
  "paid_amount": null,
  "paid_at": null,
  "order_payment": null,
  "delivery_date": "2026-12-20",
  "delivery_time_slot": "morning",
  "subtotal": 2000,
  "tax_breakdown": [
    { "tax_rate": 10, "taxable_amount": 2000, "tax_amount": 200 }
  ],
  "tax_total": 200,
  "discount_total": 0,
  "point_discount_amount": 10,
  "total_amount": 2190,
  "customer_code": "CUS-001",
  "customer_name": "顧客A",
  "used_points": 10,
  "earned_points": 0,
  "lines": [
    { "sales_code": "SKU-001", "product_name": "商品A", "quantity": 2,
      "unit_price": 1000, "tax_rate": 10, "amount": 2000 }
  ]
}
```

- `status` は pending / allocated / packed / partially_shipped（一部出荷済み）/ shipped / partially_returned（一部返品）/ fully_returned（全返品）/ cancelled のいずれか
- `carrier` は実効値（未指定で保存された場合も yamato）を返す
- `payment_method` は必須項目のため、常にいずれかの値を返す
- `payment_status` はカード決済の状態（unpaid: 未決済 / paid: 決済済み / failed: 決済失敗）。
  クレジットカード以外は unpaid のまま。`paid_amount` は検証済みの決済金額（円）、
  `paid_at` は決済日時（UTC）で、未決済ではどちらも null。
  `order_payment` は入金データ（支払い方法・金額・入金日時）で、入金済みのみ
  存在し、未入金では null
- 伝票番号は注文の表現には含まれない（伝票番号は箱割り時に箱ごとに採番される）
- 明細の `unit_price` / `tax_rate` は注文時点の販売金額（税抜）と消費税率のスナップショットで、
  `amount` は数量 × 単価（税抜）。`subtotal` は税抜小計、`tax_breakdown` は税率ごとの内訳
  （税率ごとに課税対象額を合計し1円未満切り捨て、発注と同じ計算）、
  `discount_total` はクーポン割引額、`point_discount_amount` はポイント割引額
  （1pt = 1円）、`total_amount` は税込合計から両割引を引いた金額。
  販売金額未設定の販売用商品CDを含む注文では単価・金額・小計・合計が null になる
- 削除（キャンセル）成功時は、cancelled になった注文の表現を返す。使用ポイントは顧客残高へ返還される
- 出荷完了時に注文の税込金額（クーポン割引後・ポイント割引後）×顧客ランク別還元率（1〜5%、切り捨て）のポイントが顧客へ付与され、`earned_points` に反映される。ポイントで支払った分には付与しない。返品では返品割合に応じて付与ポイントを取り消し、返品取消で復元する（残高不足分は未回収として将来の付与等から相殺。customers-points.md 参照）

## エラー形式

すべてのエラーは `{ "errors": [ ... ] }` の形で返す。
検証エラーは「項目: メッセージ」の形で項目別に返す
（明細のエラーは `lines[行番号].項目` で特定できる形にする）。

```json
{ "errors": ["lines[1].sales_code: 販売用商品CD「NO-SUCH」が存在しません"] }
```

| ステータス | 場面 |
|---|---|
| 401 Unauthorized | APIキーがない・不正・サーバー側にキーが未設定 |
| 404 Not Found | 注文番号に一致する注文が存在しない |
| 409 Conflict | pending でない注文への更新・削除（業務ガード違反） |
| 422 Unprocessable Entity | 検証エラー（必須不足、注文番号の重複、存在しない販売用商品CD、数量不正など） |
| 429 Too Many Requests | レート制限の超過（APIキーごとに1分あたりの上限。`Retry-After` ヘッダー付き） |

## 業務ガード

画面側と共通の規則をAPIでも守る。

- **更新・削除ができるのは status が pending（未出荷）の注文だけ**。
  allocated / packed / shipped / partially_returned / fully_returned / cancelled の注文は 409 を返し、理由を示す
  （例: 「引当済みの注文は変更できません。先に引当を取り消してください」）
- **削除は物理削除ではなく、ステータスを cancelled にする論理削除**。
  履歴として注文は残る
- 既に cancelled の注文への DELETE は冪等にはせず **409** を返す
  （「既にキャンセル済みです」と理由を示す）
- 同じ注文番号が既に存在する状態での登録は 422（order_number の重複として返す）

## 引当API

注文に対する在庫引当の依頼と取消。按分ルールや業務ガードは画面・バッチと共通で、
一括引当は対象外（1注文ずつのみ）。

### 引当依頼

`POST /api/v1/orders/:order_number/allocations`

ボディはフラットな JSON オブジェクト（ラッパーキーなし）。

| 項目 | 必須 | 説明 |
|---|---|---|
| warehouse_code | ○ | 引当する倉庫のコード（倉庫マスターに存在すること）。1注文の引当は単一倉庫内のみで、倉庫を跨いだ引当はしない |

```bash
curl -X POST http://localhost:3000/api/v1/orders/EXT-2026-001/allocations \
  -H "Authorization: Bearer dev-key-1" \
  -H "Content-Type: application/json" \
  -d '{"warehouse_code":"MAIN"}'
```

成功時は 201 で、注文の表現に `warehouse_code` と引当結果 `allocations` を加えて返す。
按分は FEFO（賞味期限の早い順 → 同期限ならロケーションコード・棚コードの若い順、
期限なしは最後尾）に自動で行う。

```json
{
  "order_number": "EXT-2026-001",
  "status": "allocated",
  "recipient_name": "山田太郎",
  "recipient_address": "東京都千代田区1-1-1",
  "recipient_phone": "090-0000-0000",
  "carrier": "yamato",
  "payment_method": "credit_card",
  "payment_status": "unpaid",
  "paid_amount": null,
  "paid_at": null,
  "order_payment": null,
  "delivery_date": "2026-12-20",
  "customer_code": "CUS-001",
  "customer_name": "顧客A",
  "used_points": 0,
  "earned_points": 0,
  "warehouse_code": "MAIN",
  "lines": [
    { "sales_code": "SKU-001", "product_name": "商品A", "quantity": 15 }
  ],
  "allocations": [
    { "sku": "SKU-001", "quantity": 10, "location_code": "A001", "shelf_code": "001" },
    { "sku": "SKU-001", "quantity": 5, "location_code": "A001", "shelf_code": "002" }
  ]
}
```

- 引当では在庫数を減らさず、棚別の「引当済み数」を増やす（在庫の減算は出庫処理で行う）
- 引当は在庫確保のみで、伝票番号は採番されない（伝票番号は箱割り時に箱ごとに採番される）
- **在庫不足の場合は部分引当をせず、注文全体をエラーにする**。
  422 で、不足している明細ごとに販売用商品CD・必要数・引当可能数が分かる形で返す

```json
{ "errors": ["lines: 販売用商品CD「SKU-001」の在庫が不足しています（必要数: 31、引当可能数: 30）"] }
```

### 引当取消

`DELETE /api/v1/orders/:order_number/allocations`（ボディなし）

成功時は 200 で、取消後の注文の表現を返す（status は pending に戻り、
`warehouse_code` は null、`allocations` は空になる）。

### 引当APIのエラー

注文APIと共通のエラー形式（`{ "errors": [...] }`）で返す。

| ステータス | 場面 |
|---|---|
| 401 Unauthorized | APIキーがない・不正・サーバー側にキーが未設定 |
| 404 Not Found | 注文番号に一致する注文が存在しない |
| 409 Conflict | 引当依頼: pending でない注文（引当済み・箱割り済み・一部出荷済み・出荷済み・キャンセル済み）。引当取消: allocated でない注文（未引当・箱割り済み・一部出荷済み・出荷済み・キャンセル済み） |
| 422 Unprocessable Entity | warehouse_code の未指定・存在しない倉庫コード、在庫不足 |

- 引当を取り消せるのは allocated（引当済み）の注文だけ。
  packed（箱割り済み）以降は 409 を返す（箱割り済みは先に画面で箱割りを取り消す必要があり、一部出荷済み以降は取り消せない）
- 未引当（pending）の注文への引当取消は 409（「引当されていません」）
