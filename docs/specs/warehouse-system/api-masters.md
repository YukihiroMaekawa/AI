# マスターAPI仕様（外部システム連携）

外部システム（EC・基幹システムなど）から画面を介さずにマスター
（商品・倉庫・ロケーション・棚・仕入先・顧客）を登録・参照・更新・削除する
ための Public な JSON API。商品マスターを外部で管理している場合に、
注文API（[api-orders.md](./api-orders.md)）の前提として販売用商品CDを
同期する用途や、入庫予定API（[api-inbound.md](./api-inbound.md)）の
前提として仕入先コードを同期する用途、注文APIの前提として顧客コードを同期する用途を想定する。

アーティスト・会場マスターは商品画面の事前準備として画面から登録し、
商品APIでは既存の商品企画コード・会場コードを参照する（これらの登録APIは提供しない）。

- ベースパス: `/api/v1`
- 識別子は内部IDではなく **各マスターのコード** を使う
  （ロケーションは倉庫コードとの組、棚は倉庫コード・ロケーションコードとの組）
- 認証・エラーの形式は注文APIと共通（下記）

## 認証

注文APIと共通。

- 全エンドポイントで API キーが必須。
  `Authorization: Bearer <APIキー>` ヘッダーで送る
- 許可キーは環境変数 `ORDER_API_KEYS`（カンマ区切りで複数指定可）から読む
- **キーが未設定・空の環境では全リクエストを 401 にする**（fail-closed）
- キーの照合はダイジェスト同士の定数時間比較で行う
- 認証失敗時は `401` と JSON エラーを返す

## エンドポイント

### 商品

| 操作 | メソッドとパス | 成功時のステータス |
|---|---|---|
| 一覧 | GET /api/v1/products | 200 |
| 登録 | POST /api/v1/products | 201 |
| 参照 | GET /api/v1/products/:code | 200 |
| 更新 | PATCH /api/v1/products/:code | 200 |
| 削除 | DELETE /api/v1/products/:code | 200 |

### 倉庫

| 操作 | メソッドとパス | 成功時のステータス |
|---|---|---|
| 一覧 | GET /api/v1/warehouses | 200 |
| 登録 | POST /api/v1/warehouses | 201 |
| 参照 | GET /api/v1/warehouses/:code | 200 |
| 更新 | PATCH /api/v1/warehouses/:code | 200 |
| 削除 | DELETE /api/v1/warehouses/:code | 200 |

### ロケーション（倉庫配下）

| 操作 | メソッドとパス | 成功時のステータス |
|---|---|---|
| 一覧 | GET /api/v1/warehouses/:warehouse_code/locations | 200 |
| 登録 | POST /api/v1/warehouses/:warehouse_code/locations | 201 |
| 参照 | GET /api/v1/warehouses/:warehouse_code/locations/:code | 200 |
| 更新 | PATCH /api/v1/warehouses/:warehouse_code/locations/:code | 200 |
| 削除 | DELETE /api/v1/warehouses/:warehouse_code/locations/:code | 200 |

### 棚（ロケーション配下）

| 操作 | メソッドとパス | 成功時のステータス |
|---|---|---|
| 一覧 | GET /api/v1/warehouses/:warehouse_code/locations/:location_code/shelves | 200 |
| 登録 | POST /api/v1/warehouses/:warehouse_code/locations/:location_code/shelves | 201 |
| 参照 | GET /api/v1/warehouses/:warehouse_code/locations/:location_code/shelves/:code | 200 |
| 更新 | PATCH /api/v1/warehouses/:warehouse_code/locations/:location_code/shelves/:code | 200 |
| 削除 | DELETE /api/v1/warehouses/:warehouse_code/locations/:location_code/shelves/:code | 200 |

- 階層の親はURLで決まる。親と子の組が実在しない組み合わせ
  （別倉庫配下のロケーションを指定するなど）は `404` を返す
- 親を指定する項目（warehouse_id / location_id）はボディでは受け付けない

### 仕入先

| 操作 | メソッドとパス | 成功時のステータス |
|---|---|---|
| 一覧 | GET /api/v1/suppliers | 200 |
| 登録 | POST /api/v1/suppliers | 201 |
| 参照 | GET /api/v1/suppliers/:code | 200 |
| 更新 | PATCH /api/v1/suppliers/:code | 200 |
| 削除 | DELETE /api/v1/suppliers/:code | 200 |

仕入先の項目は `code` / `name` / `address` / `closing_day`（請求管理の締め日。
1〜31、31は末日。省略時は31）/ `payment_destinations`。

### 顧客

| 操作 | メソッドとパス | 成功時のステータス |
|---|---|---|
| 一覧 | GET /api/v1/customers | 200 |
| 登録 | POST /api/v1/customers | 201 |
| 参照 | GET /api/v1/customers/:code | 200 |
| 更新 | PATCH /api/v1/customers/:code | 200 |
| 削除 | DELETE /api/v1/customers/:code | 200 |

## リクエスト形式

ボディはフラットな JSON オブジェクト（ラッパーキーなし）。

### 商品

商品はコード・名称・商品企画だけを持ち、商品特性と商品戸籍は `variants` 配列で送る。
登録時は `variants` が1件以上必須。更新で `variants` を省略すると特性は変更せず、
送ると特性の集合を置き換える（既存特性は販売用商品CDまたはSKUで一致させ、
送られなかった既存特性は削除する。在庫・注文等が参照する特性は削除できない）。

| 項目 | 登録時 | 説明 |
|---|---|---|
| code | ○ | 商品コード（一意）。更新では変更不可（URLの値が正で、ボディの値は無視する） |
| name | ○ | 商品名 |
| product_plan_code | | 商品企画コード（任意。販売期間外の企画の商品は注文登録不可）。存在しないコードは 422。null や空文字で未設定に戻せる。チケット企画は事前に画面で作成する |
| venue_code | | 会場コード。チケット公演では必須。存在しないコードは 422。会場マスターは事前に登録する |
| variants | ○ | 商品特性の配列（1件以上） |
| variants[].sales_code | ○ | 販売用商品CD（一意）。注文登録の単位 |
| variants[].sku | ○ | SKU（一意）。在庫・入庫・発注の単位 |
| variants[].color / size | | 色・サイズ。同じ商品内で組み合わせ一意。チケットでは通常未設定 |
| variants[].ticket_type | | チケット種別（チケット販売企画の商品で必須） |
| variants[].price | | 販売金額（税抜、0以上の整数、円。未指定なら null） |
| variants[].tax_rate | | 消費税率（10 / 8。未指定なら 10） |
| variants[].category | ○* | 通常品・紙チケットのカテゴリ（商品戸籍）。QRコード・コンビニ発券では不要 |
| variants[].weight_grams | ○* | 通常品・紙チケットの重量（g、1以上の整数。商品戸籍）。QRコード・コンビニ発券では不要 |
| variants[].packing_type | ○* | 通常品・紙チケットの梱包区分（small / medium / large / fragile。商品戸籍）。QRコード・コンビニ発券では不要 |
| variants[].mail_delivery / cool_delivery | | メール便／クール便フラグ（商品戸籍。同時ONは422） |
| variants[].fragile / hazardous | | 割れ物／危険物フラグ（商品戸籍） |
| variants[].packaging_size | ○* | 通常品・紙チケットの梱包サイズ区分（80・100・200。商品戸籍）。QRコード・コンビニ発券では不要 |
| variants[].volume_rate | | 容積率（1〜100。商品戸籍） |
| variants[].low_stock_threshold | | 在庫下限数（SKU単位。商品戸籍） |
| variants[].default_supplier_code | | 既定仕入先コード（商品戸籍。存在しないコードは422） |
| variants[].coupon | | クーポンフラグ（商品戸籍） |
| variants[].subscription_delivery | | 定期配送可否（商品戸籍） |
| variants[].artist_ticket | | 在庫管理対象外のチケットか。QRコード・コンビニ発券では true、紙チケットでは false。true の場合、在庫・入庫・発注・引当・箱割り対象外 |

`○*` は通常品および紙チケットで必須。QRコード・コンビニ発券では `artist_ticket=true` とし在庫属性を設定しない。紙チケットは `artist_ticket=false` として通常の出庫・配送フローを使う。

### 倉庫

| 項目 | 登録時 | 説明 |
|---|---|---|
| code | ○ | 倉庫コード（一意）。更新では変更不可（ボディの値は無視する） |
| name | ○ | 倉庫名 |

### ロケーション

| 項目 | 登録時 | 説明 |
|---|---|---|
| code | ○ | ロケーションコード（**倉庫単位で一意**）。更新では変更不可（ボディの値は無視する） |
| name | ○ | ロケーション名 |
| priority | | 優先順位（出荷口からの近さ。1以上の整数、小さいほど近い。未指定なら100。ABC分析の移動提案に使う） |

### 棚

| 項目 | 登録時 | 説明 |
|---|---|---|
| code | ○ | 棚コード（**ロケーション単位で一意**）。更新では変更不可（ボディの値は無視する） |
| name | | 棚名（任意） |

### 仕入先

| 項目 | 登録時 | 説明 |
|---|---|---|
| code | ○ | 仕入先コード（一意）。更新では変更不可（ボディの値は無視する） |
| name | ○ | 仕入先名 |
| address | | 住所（任意） |
| payment_destinations | | 支払い先のリスト（`[{ currency, address }]`。登録・更新は `payment_destinations_attributes`） |

### 顧客

| 項目 | 登録時 | 説明 |
|---|---|---|
| code | ○ | 顧客コード（一意）。更新では変更不可（ボディの値は無視する） |
| name | ○ | 顧客名 |
| address | | 住所（任意） |
| phone | | 電話番号（任意） |
| email | | メールアドレス（任意、形式チェックあり） |

ポイント残高 `point_balance` とランク `rank`・還元率 `point_rate_percent`・累計購入金額 `cumulative_purchase_amount` はレスポンスに含むが、登録・更新では受け付けない
（注文の利用・付与・返還でのみ増減する。詳細は customers-points.md）。

- 更新（PATCH）は **送られた項目だけ** を更新する（送らない項目は維持する）
- コードの重複は検証エラーとして `422` を返す（一覧の項目エラーに含まれる）

## レスポンス形式

### 単体

成功時はマスターの JSON 表現を返す。

```json
// 商品
{
  "code": "0001",
  "name": "洋服",
  "product_plan_code": null,
  "sales_type": "standard",
  "ticket_issuance_method": null,
  "artist_code": null,
  "venue_code": null,
  "orderable": true,
  "variants": [
    {
      "sales_code": "0001-1", "sku": "1111", "color": "白", "size": "100",
      "ticket_type": null, "artist_ticket": false,
      "price": 1000, "tax_rate": 10, "category": "衣料", "weight_grams": 300,
      "packing_type": "small", "packaging_size": 100,
      "mail_delivery": false, "cool_delivery": false,
      "fragile": false, "hazardous": false, "volume_rate": 20,
      "low_stock_threshold": 10, "default_supplier_code": "SUP-001",
      "coupon": false, "subscription_delivery": false, "units_per_box": 5, "image_url": null, "orderable": true
    }
  ]
}
```

- 特性ごとの `image_url` は商品画像の表示用パス（未登録なら null）。API からの画像アップロードは受け付けない
- 特性ごとの `units_per_box` は容積率から導く値（1箱に入る個数）で、
  計算ルールはサーバー側（Shipping::BoxCapacity）が持つ。volume_rate 未設定なら null
- 倉庫は `{ "code", "name" }`、仕入先は `{ "code", "name", "address", "payment_destinations" }`、顧客は `{ "code", "name", "address", "phone", "email", "point_balance", "rank", "point_rate_percent", "cumulative_purchase_amount" }`、
  ロケーションは親の `warehouse_code` と `priority` を、
  棚は親の `warehouse_code` と `location_code` を含めて返す
- 削除成功時は、削除したマスターの JSON 表現を `200` で返す

### 一覧

一覧は **20件ごとのページング**（画面と同じ規則）。
`page` クエリパラメータでページを指定する（未指定は1ページ目）。

```json
{
  "products": [ { "code": "SKU-001", "...": "..." } ],
  "pagination": { "page": 1, "total_pages": 3, "total_count": 45 }
}
```

配列のキーはリソース名（products / warehouses / locations / shelves / suppliers / customers）。

## 削除ガード

削除は **物理削除**。ただし業務データがぶら下がるマスターは削除できず、
`409` で理由を返す（画面側と同じモデル側のガード）。

| 対象 | 削除できない条件 | 理由の文言 |
|---|---|---|
| 商品 | 注文明細・在庫・入庫予定・発注が存在する | 注文または在庫が存在する商品は削除できません（入庫予定・発注の場合も同様の文言） |
| 倉庫 | ロケーションが存在する | ロケーションが存在する倉庫は削除できません |
| ロケーション | 棚が存在する | 棚が存在するロケーションは削除できません |
| 棚 | 在庫が存在する | 在庫が存在する棚は削除できません |
| 仕入先 | 入庫予定が存在する | 入庫予定が存在する仕入先は削除できません |
| 顧客 | 注文またはポイント履歴が存在する | 注文が存在する顧客は削除できません／ポイント履歴が存在する顧客は削除できません |

## エラー形式

すべてのエラーは `{ "errors": [...] }` 形式で返す。
検証エラーは「項目: メッセージ」の形（:base のメッセージはそのまま）。

| ステータス | 意味 |
|---|---|
| 401 | APIキーがない・不正・未設定（fail-closed） |
| 404 | 指定したコードのマスターが存在しない（階層の組が違う場合を含む） |
| 409 | 削除ガードに抵触した |
| 422 | 検証エラー（必須不足・コード重複・値の範囲外など） |
| 429 | レート制限の超過（注文APIと共通。詳細は api-orders.md の「レート制限」） |

### 試し方

```bash
export ORDER_API_KEYS="dev-key-1"
bin/dev  # または bin/rails server

curl -X POST http://localhost:3000/api/v1/products \
  -H "Authorization: Bearer dev-key-1" \
  -H "Content-Type: application/json" \
  -d '{"code":"0001","name":"洋服","variants":[{"sales_code":"0001-1","sku":"1111","color":"白","size":"100","price":1000,"category":"衣料","weight_grams":300,"packing_type":"small","packaging_size":100,"volume_rate":20}]}'
```
