# 注文API仕様（外部システム連携）

外部システム（EC・基幹システムなど）から画面を介さずに注文を登録・参照・
更新・削除（キャンセル）するための Public な JSON API。
既存のCSV取り込みが「一括・手動」なのに対し、APIは「1件ずつ・リアルタイム連携」
の位置づけとする。

- ベースパス: `/api/v1`
- 識別子は内部IDではなく **注文番号** を使う
- 引当・箱割り・伝票・出庫などの後工程はAPIの対象外（画面/バッチで処理する）
- 出荷完了などを外部へ通知する Webhook は設けない

## 認証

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

curl -X POST http://localhost:3100/api/v1/orders \
  -H "Authorization: Bearer dev-key-1" \
  -H "Content-Type: application/json" \
  -d '{"order_number":"EXT-2026-001","recipient_name":"山田太郎",
       "recipient_address":"東京都千代田区1-1-1","delivery_date":"2026-12-20",
       "lines":[{"product_code":"SKU-001","quantity":2}]}'
```

## エンドポイント

| 操作 | メソッドとパス | 成功時のステータス |
|---|---|---|
| 登録 | POST /api/v1/orders | 201 |
| 参照 | GET /api/v1/orders/:order_number | 200 |
| 更新 | PATCH /api/v1/orders/:order_number | 200 |
| 削除（キャンセル） | DELETE /api/v1/orders/:order_number | 200 |

## リクエスト形式（登録・更新共通）

ボディはフラットな JSON オブジェクト（ラッパーキーなし）。

| 項目 | 必須 | 説明 |
|---|---|---|
| order_number | 登録時のみ ○ | 注文番号（一意）。更新では変更不可（URLの値が正で、ボディの値は無視する） |
| recipient_name | ○ | お届け先 氏名 |
| recipient_address | ○ | お届け先 住所 |
| recipient_phone | | お届け先 電話番号 |
| carrier | | 配送業者（yamato / sagawa / japan_post / seino）。空または未指定なら yamato（ヤマト運輸） |
| delivery_date | ○ | 配送予定日（YYYY-MM-DD）。注文モデル共通の規則として必須（画面・CSVと同一） |
| lines | ○ | 明細の配列。1件以上必要 |
| lines[].product_code | ○ | 商品コード（商品マスターに存在すること） |
| lines[].quantity | ○ | 個数（1以上の整数） |

- 明細の商品は **商品コード** で解決する。存在しないコードがある場合は
  登録・更新を行わず、どの明細が原因かを特定できる形で 422 を返す
- 同じ商品コードが複数行ある場合は合算して1明細にする（画面・CSVと同じ規則）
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
  "carrier": "yamato",
  "delivery_date": "2026-12-20",
  "slip_number": null,
  "lines": [
    { "product_code": "SKU-001", "product_name": "商品A", "quantity": 2 }
  ]
}
```

- `status` は pending / allocated / packed / shipped / cancelled のいずれか
- `carrier` は実効値（未指定で保存された場合も yamato）を返す
- `slip_number` は引当時に採番されるまでは null
- 削除（キャンセル）成功時は、cancelled になった注文の表現を返す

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
| 404 Not Found | 注文番号に一致する注文が存在しない |
| 409 Conflict | pending でない注文への更新・削除（業務ガード違反） |
| 422 Unprocessable Entity | 検証エラー（必須不足、注文番号の重複、存在しない商品コード、数量不正など） |

## 業務ガード

画面側と共通の規則をAPIでも守る。

- **更新・削除ができるのは status が pending（未出荷）の注文だけ**。
  allocated / packed / shipped / cancelled の注文は 409 を返し、理由を示す
  （例: 「引当済みの注文は変更できません。先に引当を取り消してください」）
- **削除は物理削除ではなく、ステータスを cancelled にする論理削除**。
  履歴として注文は残る
- 既に cancelled の注文への DELETE は冪等にはせず **409** を返す
  （「既にキャンセル済みです」と理由を示す）
- 同じ注文番号が既に存在する状態での登録は 422（order_number の重複として返す）
