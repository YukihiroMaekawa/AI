# 入金データ取り込み仕様

## 取り込み元

入金CSVはGCSバケット直下に支払い方法ごとのフォルダを作り、CSVを配置する。
ローカル確認では `PAYMENT_IMPORT_LOCAL_DIR` をルートに同じフォルダ構成を置く。

```text
bank_transfer/receipts-20261219.csv
cash_on_delivery/receipts-20261219.csv
convenience_store/receipts-20261219.csv
```

`credit_card` は外部CSV取り込みの対象外。ファイル名は `.csv` とし、オブジェクトキーを
ファイルの一意な識別子として扱う。同じキーのファイルは再スケジュールしない。

## CSV形式

UTF-8、ヘッダーあり。必須列は次のとおり。

| 列名 | 内容 | 検証 |
|---|---|---|
| `unique_key` | 入金元が付与する行ごとの一意キー | 必須、入金データ全体で一意 |
| `order_number` | 外部の注文番号 | 必須。取り込み時には注文と照合しない |
| `amount` | 入金額（円） | 正の整数 |
| `received_at` | 入金日時 | Railsが読み取れる日時 |

支払い方法はフォルダ名から決定し、CSV列には含めない。データ行ごとに処理し、
入力エラーや一意キー重複はその行だけ失敗として理由を記録する。ファイル本文の
CSV形式や必須ヘッダーが不正な場合はバッチ全体を失敗にする。

## 処理と再取り込み

- GoodJob cronで1時間ごとに保存先を確認し、新しいCSVごとに `BatchRun` を作る。
- ファイル読み込み・CSV構造などでバッチ全体が失敗した場合は、次の定期実行でそのファイルを再スケジュールする。行単位の失敗を含む完了バッチは自動で再実行しない。
- 取り込んだデータは `payment_receipts` に保存する。注文との外部キーや照合処理は持たない。
- `unique_key` のDB一意制約でも二重登録を防止する。
- CSV行の原文と状態を `payment_import_rows` に保持する。バッチ詳細の失敗行にある
  「再取り込み」からその行だけを新しいバッチとして再実行できる。
- GCS設定が不足している場合、ジョブは未設定エラーで終了し、正常完了として扱わない。

## 環境変数とローカル確認

- GCS: `GCS_PROJECT`、`GCS_BUCKET`、`GOOGLE_APPLICATION_CREDENTIALS`
  （サービスアカウント鍵ファイルのパス）
- ローカル: `PAYMENT_IMPORT_LOCAL_DIR`。指定時はGCSへ接続せず、このフォルダを使う。

ローカルでは `tmp/payment_imports/bank_transfer/sample.csv` などを置き、
`PAYMENT_IMPORT_LOCAL_DIR=tmp/payment_imports` を設定して `PaymentImportScheduleJob`
を実行する。取り込み結果・行エラー・再取り込みは `/batch_runs` で確認する。
テストはストレージクライアントを差し替え、実際のGCSには接続しない。
