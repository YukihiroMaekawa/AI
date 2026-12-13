# Webhook 仕様（外部システム連携）

業務イベントが発生したら、あらかじめ登録された URL へ JSON を POST して通知する。
Webhook は複数登録でき、それぞれが購読するイベントを選べる。

## Webhook の管理

管理画面（サイドバー「システム > Webhook」）で登録・編集・削除する。

| 項目 | 内容 |
|---|---|
| 名前 | 管理用の表示名（必須） |
| URL | 通知先 URL（`http://` または `https://` で始まること） |
| 有効/無効 | 無効な Webhook には送信しない |
| 対象イベント | イベントカタログから複数選択（チェックボックス） |
| シークレット | 登録時に自動生成される署名用シークレット。詳細画面で表示・再発行できる |

## 対象イベント

イベント名は「対象.操作」のドット形式。イベントの一覧は
`WebhookEventCatalog`（app/services/webhook_event_catalog.rb）が単一の情報源で、
管理画面のチェックボックスと発火側はすべてこれを参照する。

| イベント | 発火タイミング |
|---|---|
| product.created / product.updated / product.deleted | 商品マスターの作成・更新・削除 |
| warehouse.created / warehouse.updated / warehouse.deleted | 倉庫マスターの作成・更新・削除 |
| location.created / location.updated / location.deleted | ロケーションマスターの作成・更新・削除 |
| shelf.created / shelf.updated / shelf.deleted | 棚マスターの作成・更新・削除 |
| supplier.created / supplier.updated / supplier.deleted | 仕入先マスターの作成・更新・削除 |
| customer.created / customer.updated / customer.deleted | 顧客マスターの作成・更新・削除（ポイント残高の増減でも updated） |
| order.created | 注文の登録（画面・API・CSV取込・バッチ） |
| order.updated | 注文の内容変更（ヘッダーまたは明細の変更） |
| order.deleted | 注文の物理削除（画面からの削除） |
| order.cancelled | 注文のキャンセル（API の DELETE によるステータス変更） |
| stock.created / stock.updated / stock.deleted | 在庫の登録・編集・削除 |
| inbound_schedule.created | 入庫予定の登録（画面・API・CSV取込） |
| inbound_schedule.updated | 入庫予定の内容変更（ヘッダーまたは明細の変更） |
| inbound_schedule.deleted | 入庫予定の削除（物理削除） |
| allocation.created | 在庫引当の実行 |
| allocation.released | 引当取消 |
| packing.completed | 箱割りの実行 |
| packing.released | 箱割り取消 |
| slip_export.completed | 伝票出力の実行 |
| inspection.completed | 検品で明細が検品済みになったとき |
| shipment.completed | 出庫（箱単位） |
| inbound_schedule.received | 入庫確定の実行 |
| inbound_schedule.receiving_cancelled | 入庫取消の実行 |

補足:

- 発火経路は画面・API・バッチ・CSV のすべて。マスターと注文・在庫・入庫予定の CRUD は
  モデルコールバック（after_commit）で、業務処理は各業務サービス
  （OrderAllocator / BoxPacker / SlipExporter / InspectionVerifier / BoxShipper /
  InboundReceiver）から共通窓口の WebhookDispatcher 経由で発火する。
- 注文のステータス遷移だけの更新では order.updated は発火しない
  （遷移は allocation.created などの業務イベントで通知される）。
  入庫予定も同様に、ステータス遷移だけの更新では inbound_schedule.updated は
  発火しない（遷移は inbound_schedule.received / inbound_schedule.receiving_cancelled
  で通知される）。
- 在庫の引当・出庫による内部更新（引当済み数の増減）では stock.updated は発火しない。

## ペイロード

```json
{
  "event": "order.created",
  "occurred_at": "2026-11-30T13:00:00.000Z",
  "data": {
    "order_number": "ORD-2026-001",
    "status": "pending",
    "recipient_name": "山田太郎",
    "recipient_address": "東京都千代田区1-1-1",
    "recipient_phone": null,
    "carrier": "yamato",
    "delivery_date": "2026-12-20",
    "customer_code": "CUS-001",
    "customer_name": "顧客A",
    "used_points": 10,
    "earned_points": 0,
    "lines": [
      { "product_code": "SKU-001", "product_name": "商品A", "quantity": 2 }
    ]
  }
}
```

- `data` は変更後の対象データ全体で、形式は公開 API のレスポンス
  （Api::V1 のシリアライザ）と同じ。削除イベントの `data` は削除直前の表現。
- 引当・箱割り系のイベントでは注文の表現に引当結果（allocations）が加わり、
  packing.completed では箱の一覧（boxes、伝票番号つき）と packing_run_id も加わる。
- slip_export.completed の `data` は箱割り番号と出力した伝票の一覧。
- shipment.completed の `data` は箱（伝票）の表現。

## 送信と署名

- 送信は GoodJob の WebhookDeliveryJob で非同期に行う。業務処理はブロックしない。
- リクエストヘッダー:
  - `Content-Type: application/json`
  - `X-Webhook-Event`: イベント名
  - `X-Webhook-Delivery-Id`: 配送レコードの ID（再送でも同じ ID）
  - `X-Webhook-Signature`: `sha256=<HMAC-SHA256 の hex>`
- 署名は、Webhook ごとのシークレットを鍵として、送信ボディ（JSON 文字列）に対して
  計算した HMAC-SHA256。受信側は同じ計算を行い、署名を定数時間比較で検証する。
- タイムアウトは接続 5 秒・読み取り 10 秒。成功は HTTP 2xx。

## リトライと履歴

- 失敗（2xx 以外の応答、ネットワークエラー、タイムアウト）した場合は
  最大 3 回まで再送する。再送間隔は広めに広げる: 1 分 → 5 分 → 30 分。
  初回と合わせて最大 4 回試行し、最終失敗で配送を「失敗」とする。
- 配送ごとに送信履歴を残す（状態、試行回数、最終レスポンスコード、最終エラー、
  最終試行時刻）。試行ごとに成否・レスポンスコード・エラー内容・時刻も残る。
- 履歴は管理画面の Webhook 詳細で確認できる。
