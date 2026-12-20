# 発注 仕様

仕入先への発注を管理し、発注書PDFを発行する機能。
入庫予定とは**別々に管理**し、発注登録で入庫予定を自動生成したり、
両者を紐付けたりはしない。CSV・公開APIは持たず、画面のみ。

## データモデル

### purchase_orders（発注ヘッダー）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| order_number | string | NOT NULL, UNIQUE | 発注番号。登録時に自動採番（下記） |
| supplier_id | bigint | NOT NULL, FK → suppliers | 発注先（仕入先マスター） |
| warehouse_id | bigint | NOT NULL, FK → warehouses | 納品先倉庫 |
| order_date | date | NOT NULL | 発注日 |
| desired_delivery_date | date | NOT NULL | 納品希望日 |
| status | string (enum) | NOT NULL, default: draft | 下表参照 |
| created_at / updated_at | datetime | NOT NULL | |

- 発注番号は `PO-<発注日YYYYMMDD>-<連番6桁>`。連番は既存IDの最大値+1で、
  削除で欠番になっても重複しない

### status（発注ステータス）

| 値 | 表示 | 遷移 |
|---|---|---|
| draft | 下書き | 登録直後。編集・削除・発注・キャンセルが可能 |
| ordered | 発注済 | 下書きから「発注する」。完了・キャンセルのみ可能 |
| completed | 完了 | 発注済から「完了にする」。終端 |
| cancelled | キャンセル | 下書き／発注済から「キャンセルする」。終端 |

- 編集・削除は**下書きのみ**。発注済後は完了かキャンセルだけができる
- 完了・キャンセル済みからは遷移できない

### purchase_order_lines（発注明細）

| カラム | 型 | 制約 | 説明 |
|---|---|---|---|
| id | bigint | PK | |
| purchase_order_id | bigint | NOT NULL, FK → purchase_orders | 発注ヘッダー |
| product_id | bigint | NOT NULL, FK → products | 商品 |
| quantity | integer | NOT NULL, 1以上 | 数量 |
| unit_price | integer | NOT NULL, 0以上 | 税抜単価（円） |
| tax_rate | integer | NOT NULL, 10 または 8 | 消費税率（%） |
| created_at / updated_at | datetime | NOT NULL | |

- 明細は1件以上必須。画面フォームでは空行（商品未選択）を除外し、
  同じ商品・単価・税率の行は数量を合算する（単価や税率が違う行は分けたまま）

### 金額・税額の計算（SSoT は PurchaseOrder）

- 明細金額（税抜）= 数量 × 税抜単価
- 税抜小計 = 明細金額の合計
- 税額は**税率ごとに課税対象額を合計**し、税率を掛けて**1円未満を切り捨てる**
  （端数処理は税率ごとに1回だけ。明細ごとの切り捨てはしない）
- 合計金額（税込）= 税抜小計 + 税額合計
- 計算はすべてサーバー側で行い、画面は結果を表示するだけ

### product_registries.default_supplier_id（既定仕入先）

- 商品戸籍（SKU単位）に任意項目として既定仕入先（FK → suppliers、NULL可）を持つ
- 発注登録・編集でSKUを選んだとき、発注先が未選択で商品戸籍に既定仕入先が
  設定されていれば、発注先へ自動補完する（選択済みの発注先は上書きしない）
- 商品APIでは `default_supplier_code`（仕入先コード）で参照・設定する。
  未設定は null。存在しないコードは 422。Webhookの商品ペイロードにも含まれる

### 削除ガード

- 発注・入庫予定から参照されている仕入先、既定仕入先として設定されている
  仕入先は削除できない
- 発注明細が存在する商品は削除できない

## 画面

| 画面 | パス | 内容 |
|---|---|---|
| 発注一覧 | /purchase_orders | 発注番号・仕入先・納品先倉庫・商品・個数・合計金額（税込）・発注日・納品希望日・ステータス。発注番号・仕入先・倉庫・ステータス・発注日範囲で絞り込み |
| 発注登録 | /purchase_orders/new | 発注先・納品先倉庫・明細（SKU×個数×税抜単価×税率）・発注日・納品希望日。発注日は当日、納品希望日は7日後が初期値 |
| 発注詳細 | /purchase_orders/:id | 明細と税率ごとの内訳・小計・税額・合計。発注書PDF、編集（下書きのみ）、状態遷移、削除（下書きのみ） |
| 発注編集 | /purchase_orders/:id/edit | 下書きのみ開ける |
| 発注書PDF | /purchase_orders/:id/pdf | 仕入先宛（名称・住所）、発注番号・発注日・納品希望日・納品先倉庫、明細、税率ごとの内訳、合計金額を印字 |
| 発注提案 | /purchase_order_suggestions | 需要予測の不足SKUを既定仕入先ごとに確認し、納品先倉庫を選んで仕入先別の発注書下書きを登録 |

- サイドバーの「業務」グループに「発注」を置く
- 操作は監査ログの対象（機能「発注」）。状態遷移・PDF表示も記録する
- 発注提案は画面別の参照・追加権限で制御し、閲覧・下書き登録は監査機能「発注」として記録する。下書き登録時に需要と推奨数量をサーバーで再計算する
