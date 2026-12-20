# 在庫照会API仕様（外部システム連携）

外部システム（EC・基幹システムなど）から画面を介さずに、SKUごとの
引当可能数を照会するための Public な JSON API（読み取り専用）。
EC 側の在庫表示や販売可否判定での利用を想定する。

- ベースパス: `/api/v1`
- 識別子は内部IDではなく **SKU** を使う
- 認証・エラーの形式は注文APIと共通（下記）

## 認証

注文APIと共通。

- 全エンドポイントで API キーが必須。
  `Authorization: Bearer <APIキー>` ヘッダーで送る
- 許可キーは環境変数 `ORDER_API_KEYS`（カンマ区切りで複数指定可）から読む
- **キーが未設定・空の環境では全リクエストを 401 にする**（fail-closed）
- キーの照合はダイジェスト同士の定数時間比較で行う
- 認証失敗時は `401` と JSON エラーを返す
- レート制限も注文APIと共通（APIキーごとに1分あたり300件まで。
  超過時は `429` と `Retry-After` ヘッダー）

## エンドポイント

| 操作 | メソッドとパス | 成功時のステータス |
|---|---|---|
| 一覧 | GET /api/v1/stocks | 200 |
| 照会 | GET /api/v1/stocks/:sku | 200 |

- 一覧は在庫管理対象のSKUをSKU順に返し、20件ごとのページング
  （`?page=` でページ指定。レスポンスの `pagination` に
  `page` / `total_pages` / `total_count` を含む）
- どちらも `?warehouse_code=` を付けると、その倉庫の在庫だけを集計する
  （内訳もその倉庫のみ）。存在しない倉庫コードは `404`
- 在庫のない通常商品も `0` 件として返す（照会対象から落とさない）
- QRコード・コンビニ発券のチケットは在庫管理対象外のため一覧に含めず、個別SKU照会も404を返す。紙チケットは在庫対象として通常どおり照会できる

## レスポンス

照会（単品）:

```json
{
  "sku": "SKU-001",
  "sales_code": "SKU-001",
  "product_code": "SKU-001",
  "color": null,
  "size": null,
  "product_name": "商品A",
  "quantity": 37,
  "allocated_quantity": 2,
  "expired_quantity": 0,
  "allocatable_quantity": 35,
  "warehouses": [
    {
      "warehouse_code": "MAIN",
      "warehouse_name": "メイン倉庫",
      "quantity": 30,
      "allocated_quantity": 0,
      "expired_quantity": 0,
      "allocatable_quantity": 30
    },
    {
      "warehouse_code": "SUB",
      "warehouse_name": "サブ倉庫",
      "quantity": 7,
      "allocated_quantity": 2,
      "expired_quantity": 0,
      "allocatable_quantity": 5
    }
  ]
}
```

一覧は `{ "stocks": [上記の形, ...], "pagination": {...} }`。

| 項目 | 内容 |
|---|---|
| sku / sales_code / product_code / product_name / color / size | SKU・販売用商品CD・商品コード・商品名・色・サイズ |
| quantity | 在庫数の合計 |
| allocated_quantity | 引当済み数の合計 |
| expired_quantity | 期限切れ数の合計 |
| allocatable_quantity | 引当可能数（下記） |
| warehouses[] | 倉庫別の内訳（在庫行のある倉庫だけ、倉庫コード順）。各項目は上記と同じ集計 |

### 引当可能数の定義

引当可能数は、ロット（SKU × 棚 × 賞味期限）ごとに
「在庫数 − 引当済み数 − 期限切れ数」を計算し、**マイナスは0に丸めてから**
合計する。引当プランや欠品シミュレーションと同じ定義
（`Stock#allocatable_quantity`）で、実際に引当できる数量と一致する。
合計値同士の引き算（quantity − allocated_quantity − expired_quantity）と
一致しない場合があるのはこのため。

## エラー

エラーは `{ "errors": ["メッセージ"] }` の形式で返す。

| ステータス | 条件 |
|---|---|
| 401 | APIキーが無い・不正（未設定の環境では全件） |
| 404 | SKUが存在しない、または warehouse_code が存在しない |
| 429 | レート制限超過 |
