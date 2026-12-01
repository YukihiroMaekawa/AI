# CSV一括取り込み仕様

本書は注文CSV取り込みの仕様です。入庫予定のCSV一括登録は
[inbound-schedules.md](./inbound-schedules.md) の「CSV一括登録」を参照してください。
書き出し（エクスポート）は [csv-export.md](./csv-export.md) を参照してください。

## ファイル形式

- 文字コード: UTF-8（BOM可）
- 1行目: ヘッダー行（必須）
- 区切り: カンマ

## カラム定義（ヘッダー名と順序）

| 列 | ヘッダー | 必須 | 説明 |
|---|---|---|---|
| 1 | order_number | ○ | 注文番号（一意） |
| 2 | product_code | ○ | 商品コード（商品マスターに存在すること） |
| 3 | quantity | ○ | 個数（1以上の整数） |
| 4 | recipient_name | ○ | 出荷先 氏名 |
| 5 | recipient_address | ○ | 出荷先 住所 |
| 6 | recipient_phone | | 出荷先 電話番号 |
| 7 | delivery_date | ○ | 配送予定日（YYYY-MM-DD） |
| 8 | status | | pending / shipped / cancelled（空欄時は pending） |

## サンプル

```csv
order_number,product_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,status
ORD-2026-0001,SKU-001,3,山田太郎,東京都足立区千住3-1-1,090-0000-0000,2026-12-05,pending
ORD-2026-0002,SKU-002,1,佐藤花子,東京都荒川区南千住1-2-3,,2026-12-06,
```

## エラー処理

- 行単位で検証し、エラー行はスキップして成功分のみ取り込む
- 主なエラー: 必須項目の不足、存在しない商品コード、個数が不正、
  日付形式が不正、注文番号の重複（ファイル内および既存データ）
- 取り込み結果画面に、成功件数と「行番号 + エラー理由」の一覧を表示する
- ファイル全体が読み込めない場合（文字コード不正、ヘッダー不一致）は
  取り込みを行わず、その旨を表示する

## テンプレート

- 取り込み画面から、ヘッダー行のみのテンプレートCSVをダウンロードできる
