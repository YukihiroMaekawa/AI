# CSVエクスポート仕様

## 概要

- 注文一覧・在庫一覧・入庫予定一覧から、現在の一覧と同じ絞り込み条件で
  CSVをダウンロードできる
- 絞り込み条件は各一覧の検索パラメータをそのまま使う（エクスポート専用の
  条件は作らない）
- ページングは適用せず、条件に合う全件を出す
- ファイル形式は取り込み側の流儀に合わせる: UTF-8、1行目はヘッダー行、
  区切りはカンマ
- ファイル名は「対象_YYYYMMDD.csv」（例: `orders_20261201.csv`）

## 注文（/orders/export）

- 列定義は注文CSV取り込み（csv-import.md）と同一で、ダウンロードした
  CSVをそのまま取り込み直せる（往復可能）
- ステータスは取り込み対象に含まれないため出力しない
  （入庫予定と同じ作法）
- 注文1件につき明細行単位で1行ずつ出す（取り込み時の注文番号による
  グループ化と対になる）。明細の並びは商品コード順
- 並び順は一覧と同じ（配送予定日・注文番号順）

| 列 | ヘッダー | 内容 |
|---|---|---|
| 1 | order_number | 注文番号 |
| 2 | customer_code | 顧客コード |
| 3 | used_points | 使用ポイント |
| 4 | product_code | 商品コード |
| 5 | quantity | 個数 |
| 6 | recipient_name | 出荷先 氏名 |
| 7 | recipient_address | 出荷先 住所 |
| 8 | recipient_phone | 出荷先 電話番号 |
| 9 | delivery_date | 配送予定日（YYYY-MM-DD） |

## 入庫予定（/inbound_schedules/export）

- 列定義は入庫予定CSV取り込み（inbound-schedules.md の CSV一括登録）と
  同一で、往復可能
- 入庫予定1件につき明細行単位で1行ずつ出す。明細の並びは商品コード順
- ステータスは取り込み対象に含まれないため出力しない
- 並び順は一覧と同じ（入庫予定日・入庫予定番号順）

| 列 | ヘッダー | 内容 |
|---|---|---|
| 1 | schedule_number | 入庫予定番号 |
| 2 | supplier_code | 仕入先コード |
| 3 | warehouse_code | 倉庫コード |
| 4 | scheduled_date | 入庫予定日（YYYY-MM-DD） |
| 5 | product_code | 商品コード |
| 6 | quantity | 予定数量 |

## 在庫（/stocks/export）

- 棚・ロット単位で1行ずつ出す。倉庫・ロケーション・棚・商品はコードで表す
- 引当可能数は在庫数 − 引当済み数
- 並び順は一覧と同じ（倉庫コード・商品コード・ロケーションコード・棚コード順）

| 列 | ヘッダー | 内容 |
|---|---|---|
| 1 | warehouse_code | 倉庫コード |
| 2 | location_code | ロケーションコード |
| 3 | shelf_code | 棚コード |
| 4 | product_code | 商品コード |
| 5 | lot_number | ロット番号 |
| 6 | expiry_date | 賞味期限（YYYY-MM-DD、期限なしは空） |
| 7 | quantity | 在庫数 |
| 8 | allocated_quantity | 引当済み数 |
| 9 | available_quantity | 引当可能数（在庫数 − 引当済み数） |
| 10 | expired_quantity | 期限切れ数 |
