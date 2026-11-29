# データモデル

## products（商品マスター）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| code | string | NOT NULL, UNIQUE | 商品コード（SKU）。登録後の変更不可 |
| name | string | NOT NULL | 商品名 |
| category | string | NOT NULL | 属性: カテゴリ（例: 食品、日用品、電化製品） |
| storage_location | string | 任意 | 属性: 保管場所（例: A-01棚） |
| weight_grams | integer | NOT NULL, > 0 | 重量（g単位の整数） |
| packing_type | string (enum) | NOT NULL | 梱包区分。下表参照 |
| created_at / updated_at | datetime | NOT NULL | |

### packing_type（梱包区分）

| 値 | 表示 |
|---|---|
| small | 小箱 |
| medium | 中箱 |
| large | 大箱 |
| fragile | 壊れ物（専用梱包） |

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
| shipped | 出荷済 |
| cancelled | キャンセル |

## リレーションと削除ルール

- orders.product_id は products を参照する
- 注文が1件でも存在する商品は削除できない（画面でエラーを表示する）
- 注文の削除は物理削除とする
