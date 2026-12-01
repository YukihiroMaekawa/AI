# データモデル

## products（商品マスター）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| code | string | NOT NULL, UNIQUE | 商品コード（SKU）。登録後の変更不可 |
| name | string | NOT NULL | 商品名 |
| category | string | NOT NULL | 属性: カテゴリ（例: 食品、日用品、電化製品） |
| weight_grams | integer | NOT NULL, > 0 | 重量（g単位の整数） |
| packing_type | string (enum) | NOT NULL | 梱包区分。下表参照 |
| low_stock_threshold | integer | 任意（NULL 可）, >= 0 | 在庫下限数。全倉庫合計の引当可能数（在庫数 − 引当済み数）がこの数を下回ると在庫アラート。未設定ならアラート対象外 |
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
| code | string | NOT NULL, UNIQUE | ロケーションコード（例: A001） |
| name | string | NOT NULL | 名称（例: 第1倉庫） |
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
| shelf_id | bigint | NOT NULL, FK → shelves | 棚（ロケーションは棚から決まる） |
| quantity | integer | NOT NULL, >= 0 | 数量 |
| lot_number | string | UNIQUE | ロット番号。作成時にシステムが自動採番する（lots.md 参照） |
| expiry_date | date | 任意 | 賞味期限。期限なしも許容する |
| expired_quantity | integer | NOT NULL, >= 0, 既定 0 | 期限切れ数。期限切れワーカーが管理する（lots.md 参照） |
| created_at / updated_at | datetime | NOT NULL | |

- UNIQUE (product_id, shelf_id, expiry_date): 同じ商品 × 棚 × 賞味期限（ロット）は1レコードのみ
- 商品の合計在庫数は、その商品の stocks の quantity 合計

## allocations（引当明細）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| order_id | bigint | NOT NULL, FK → orders | 引当した注文 |
| stock_id | bigint | NOT NULL, FK → stocks | 引当元の在庫（商品 × 棚） |
| quantity | integer | NOT NULL, > 0 | 引当数量 |
| inspected_at | datetime | 任意 | 検品済みになった日時（未検品はNULL） |
| created_at / updated_at | datetime | NOT NULL | |

- UNIQUE (order_id, stock_id): 同じ注文 × 在庫は1レコードのみ
- 在庫の引当済み数 = その在庫に紐づく allocations の quantity 合計
- 引当可能数 = stocks.quantity − 引当済み数
- 引当では stocks.quantity は変えない。在庫を減らすのは出庫処理（引当明細に基づいて減算し、明細を削除する）

## orders（注文）への追加カラム

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| carrier | string | 任意 | 配送業者（yamato: ヤマト運輸 / sagawa: 佐川急便 / japan_post: 日本郵便 / seino: 西濃運輸） |

伝票番号は注文には持たせない。箱割り時に箱（shipment_boxes）ごとに採番する（詳細は stories/box-packing.md）。

## orders（注文）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| order_number | string | NOT NULL, UNIQUE | 注文番号 |
| product_id | bigint | NOT NULL, FK → products | 商品（画面では商品コードでも選択可） |
| quantity | integer | NOT NULL, > 0 | 個数 |
| recipient_name | string | NOT NULL | 出荷先 氏名 |
| recipient_address | string | NOT NULL | 出荷先 住所 |
| recipient_phone | string | 任意 | 出荷先 電話番号 |
| delivery_date | date | NOT NULL | 配送予定日 |
| status | string (enum) | NOT NULL, default: pending | 下表参照 |
| created_at / updated_at | datetime | NOT NULL | |

### status（注文ステータス）

| 値 | 表示 |
|---|---|
| pending | 未出荷 |
| allocated | 引当済 |
| shipped | 出荷済 |
| cancelled | キャンセル |

## リレーションと削除ルール

- orders.product_id は products を参照する
- stocks.product_id は products を、stocks.shelf_id は shelves を参照する
- shelves.location_id は locations を参照する
- 注文または在庫が1件でも存在する商品は削除できない（画面でエラーを表示する）
- 棚が存在するロケーション、在庫が存在する棚は削除できない
- 注文の削除は物理削除とする
