# 入庫予定API仕様（外部システム連携）

外部システム（購買・基幹システムなど）から画面を介さずに入庫予定を
登録・参照・更新・削除し、入庫確定・入庫取消を行うための Public な JSON API。
仕入先マスターの同期はマスターAPI（[api-masters.md](./api-masters.md)）を、
入庫予定そのものの業務ルールは [inbound-schedules.md](./inbound-schedules.md) を参照。

- ベースパス: `/api/v1`
- 識別子は内部IDではなく **入庫予定番号** を使う
- 部分入庫はしない（入庫確定は予定単位で全明細一括。画面側と共通）
- 入庫予定・仕入先の変更は Webhook でも通知される
  （supplier.created / updated / deleted、inbound_schedule.created / updated /
  deleted / received / receiving_cancelled。詳細は [webhooks.md](./webhooks.md) を参照）

## 認証

注文API・マスターAPIと共通。

- 全エンドポイントで API キーが必須。
  `Authorization: Bearer <APIキー>` ヘッダーで送る
- 許可キーは環境変数 `ORDER_API_KEYS`（カンマ区切りで複数指定可）から読む
- **キーが未設定・空の環境では全リクエストを 401 にする**（fail-closed）
- キーの照合はダイジェスト同士の定数時間比較で行う
- 認証失敗時は `401` と JSON エラーを返す

### 設定方法（開発環境での試し方）

```bash
export ORDER_API_KEYS="dev-key-1,dev-key-2"
bin/dev  # または bin/rails server

curl -X POST http://localhost:3000/api/v1/inbound_schedules \
  -H "Authorization: Bearer dev-key-1" \
  -H "Content-Type: application/json" \
  -d '{"schedule_number":"EXT-INB-001","supplier_code":"SUP-001",
       "warehouse_code":"MAIN","scheduled_date":"2026-12-20",
       "lines":[{"product_code":"SKU-001","quantity":10}]}'
```

## エンドポイント

| 操作 | メソッドとパス | 成功時のステータス |
|---|---|---|
| 登録 | POST /api/v1/inbound_schedules | 201 |
| 参照 | GET /api/v1/inbound_schedules/:schedule_number | 200 |
| 更新 | PATCH /api/v1/inbound_schedules/:schedule_number | 200 |
| 削除 | DELETE /api/v1/inbound_schedules/:schedule_number | 200 |
| 入庫確定 | POST /api/v1/inbound_schedules/:schedule_number/receiving | 201 |
| 入庫取消 | DELETE /api/v1/inbound_schedules/:schedule_number/receiving | 200 |

## リクエスト形式（登録・更新共通）

ボディはフラットな JSON オブジェクト（ラッパーキーなし）。

| 項目 | 必須 | 説明 |
|---|---|---|
| schedule_number | 登録時のみ ○ | 入庫予定番号（一意）。更新では変更不可（URLの値が正で、ボディの値は無視する） |
| supplier_code | ○ | 仕入先コード（仕入先マスターに存在すること） |
| warehouse_code | ○ | 入庫先の倉庫コード（倉庫マスターに存在すること） |
| scheduled_date | ○ | 入庫予定日（YYYY-MM-DD） |
| lines | ○ | 明細の配列。1件以上必要 |
| lines[].product_code | ○ | 商品コード（商品マスターに存在すること） |
| lines[].quantity | ○ | 予定数量（1以上の整数） |

- 仕入先・倉庫・明細の商品は **各マスターのコード** で解決する。
  存在しないコードがある場合は登録・更新を行わず、
  どの項目・明細が原因かを特定できる形で 422 を返す
- 同じ商品コードが複数行ある場合は合算して1明細にする（画面・CSVと同じ規則）
- 登録時のステータスは常に pending（予定）。ボディで status は指定できない
- 更新（PATCH）は **送られた項目だけ** を更新する。
  lines を送った場合のみ明細を全差し替えし、送らない場合は明細を維持する。
  supplier_code / warehouse_code も送った場合のみ差し替える

## レスポンス形式

成功時は入庫予定の JSON 表現を返す。

```json
{
  "schedule_number": "EXT-INB-001",
  "status": "pending",
  "supplier_code": "SUP-001",
  "supplier_name": "仕入先A",
  "warehouse_code": "MAIN",
  "scheduled_date": "2026-12-20",
  "lines": [
    { "product_code": "SKU-001", "product_name": "商品A", "quantity": 10,
      "location_code": null, "shelf_code": null, "received_at": null }
  ]
}
```

- `status` は pending（予定）/ received（入庫済）のいずれか
- 明細の `location_code` / `shelf_code` / `received_at` は入庫確定で
  記録される入庫棚と入庫日時で、確定までは null。
  入庫取消でクリアされ、再び null になる
- 削除成功時は、削除した入庫予定の表現を `200` で返す

## エラー形式

すべてのエラーは `{ "errors": [ ... ] }` の形で返す。
検証エラーは「項目: メッセージ」の形で項目別に返す
（明細のエラーは `lines[行番号].項目` で特定できる形にする）。

```json
{ "errors": ["lines[1].product_code: 商品コード「NO-SUCH」が存在しません"] }
```

| ステータス | 場面 |
|---|---|
| 401 Unauthorized | APIキーがない・不正・サーバー側にキーが未設定 |
| 404 Not Found | 入庫予定番号に一致する入庫予定が存在しない |
| 409 Conflict | 入庫済みの入庫予定への更新・削除、状態に合わない入庫確定・入庫取消（業務ガード違反） |
| 422 Unprocessable Entity | 検証エラー（必須不足、入庫予定番号の重複、存在しない仕入先・倉庫・商品コード、数量不正、棚の解決エラー、入庫取消のブロックなど） |
| 429 Too Many Requests | レート制限の超過（注文APIと共通。詳細は api-orders.md の「レート制限」） |

## 業務ガード

画面側と共通の規則をAPIでも守る。

- **更新・削除ができるのは status が pending（予定）の入庫予定だけ**。
  received（入庫済み）の入庫予定は 409 を返し、理由を示す
  （更新は「入庫済みの入庫予定は変更できません。先に入庫を取り消してください」）
- **削除は物理削除**（注文APIの論理削除と違い、入庫予定には取消に相当する
  ステータスが無いため、画面と同じ物理削除にする）
- 同じ入庫予定番号が既に存在する状態での登録は 422
  （schedule_number の重複として返す）

## 入庫確定・入庫取消API

入庫予定に対する入庫確定と、その取消。確定・取消のルールや業務ガードは
画面と共通で、実処理は画面と同じサービス（Inbound::InboundReceiver）を使う
（1注文ずつの処理で、一括入庫は対象外）。

### 入庫確定

`POST /api/v1/inbound_schedules/:schedule_number/receiving`

ボディはフラットな JSON オブジェクト（ラッパーキーなし）。
明細ごとに、入庫先の棚をロケーションコード＋棚コードで指定する
（棚コードはロケーション単位で一意のため、この組で入庫予定の倉庫配下の
棚が1つに定まる）。

| 項目 | 必須 | 説明 |
|---|---|---|
| lines | ○ | 明細ごとの棚指定の配列。**入庫予定の全明細分** が必要（部分入庫はしない） |
| lines[].product_code | ○ | 商品コード（入庫予定の明細に存在すること） |
| lines[].location_code | ○ | 入庫先のロケーションコード |
| lines[].shelf_code | ○ | 入庫先の棚コード |
| lines[].expiry_date | - | 賞味期限（YYYY-MM-DD）。省略・null は期限なしロット。日付形式が不正な場合は 422。在庫は「棚 × 賞味期限（ロット）」で振り分ける（lots.md 参照） |

```bash
curl -X POST http://localhost:3000/api/v1/inbound_schedules/EXT-INB-001/receiving \
  -H "Authorization: Bearer dev-key-1" \
  -H "Content-Type: application/json" \
  -d '{"lines":[{"product_code":"SKU-001","location_code":"A001","shelf_code":"001"}]}'
```

成功時は 201 で、入庫済みになった入庫予定の表現を返す
（明細に location_code / shelf_code / expiry_date / received_at が記録される）。

- 指定した棚の在庫（stocks）に予定数量を加算し、
  product_stocks は既存の仕組みで自動同期される
- 全明細の加算は1つのトランザクションで囲み、途中で失敗したら
  全て巻き戻す（画面側と共通）
- 棚は入庫予定の倉庫配下のものだけを受け付ける。別倉庫の棚や
  存在しない棚の指定は 422 を返す

### 入庫取消

`DELETE /api/v1/inbound_schedules/:schedule_number/receiving`（ボディなし）

成功時は 200 で、取消後の入庫予定の表現を返す（status は pending に戻り、
明細の location_code / shelf_code / received_at は null になる）。

- 入庫した棚の在庫から入庫分を差し引く
- 明細ごとに「その棚の在庫数 − 引当済み数」が入庫数量以上あることが
  取消の条件。入庫分が引当・出庫で使われている明細が1つでもあれば
  **何も差し引かず**、422 で明細ごとの理由を返す

```json
{ "errors": ["SKU-001 商品A（A001 第1倉庫 / 棚001）: 在庫数17 − 引当済み数15 = 2 のため、入庫分7を取り消せません"] }
```

### 入庫確定・入庫取消APIのエラー

入庫予定APIと共通のエラー形式（`{ "errors": [...] }`）で返す。

| ステータス | 場面 |
|---|---|
| 401 Unauthorized | APIキーがない・不正・サーバー側にキーが未設定 |
| 404 Not Found | 入庫予定番号に一致する入庫予定が存在しない |
| 409 Conflict | 入庫確定: pending でない入庫予定（入庫済み）。入庫取消: received でない入庫予定（予定） |
| 422 Unprocessable Entity | 明細分の棚指定の欠落、入庫予定明細にない商品コード、別倉庫の棚・存在しない棚の指定、入庫取消のブロック（在庫が使われている） |
| 429 Too Many Requests | レート制限の超過（注文APIと共通。詳細は api-orders.md の「レート制限」） |
