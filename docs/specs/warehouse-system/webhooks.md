# Webhook 仕様（外部システム連携）

業務イベントが発生したら、あらかじめ登録された URL へ JSON を POST して通知する。
Webhook は複数登録でき、それぞれが購読するイベントを選べる。

## Webhook の管理

管理画面（サイドバー「システム > Webhook」）で登録・編集・削除する。

| 項目 | 内容 |
|---|---|
| 名前 | 管理用の表示名（必須） |
| URL | 通知先 URL（`http://` または `https://` で始まること。内部アドレスを指すものは登録不可） |
| 有効/無効 | 無効な Webhook には送信しない |
| 対象イベント | イベントカタログから複数選択（チェックボックス） |
| シークレット | 登録時に自動生成される署名用シークレット。詳細画面で表示・再発行できる |

## 対象イベント

イベント名は「対象.操作」のドット形式。イベントの一覧は
`Webhooks::EventCatalog`（app/services/webhooks/event_catalog.rb）が単一の情報源で、
管理画面のチェックボックスと発火側はすべてこれを参照する。

| イベント | 発火タイミング |
|---|---|
| product.created / product.updated / product.deleted | 商品マスターの作成・更新・削除 |
| warehouse.created / warehouse.updated / warehouse.deleted | 倉庫マスターの作成・更新・削除 |
| location.created / location.updated / location.deleted | ロケーションマスターの作成・更新・削除 |
| shelf.created / shelf.updated / shelf.deleted | 棚マスターの作成・更新・削除 |
| supplier.created / supplier.updated / supplier.deleted | 仕入先マスターの作成・更新・削除 |
| customer.created / customer.updated / customer.deleted | 顧客マスターの作成・更新・削除（ポイント残高の増減でも updated） |
| coupon.created / coupon.updated / coupon.deleted | クーポンの発行・更新・削除（対象顧客・商品紐付けの変更でも updated） |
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
| return.created | 返品登録（箱単位） |
| return.cancelled | 返品取消 |
| return.restocked | 返品の在庫戻し |
| sale.recorded | 売上計上（出荷完了時に注文単位で1回） |
| point.expired | ポイント失効（顧客単位。失効バッチと遅延失効のどちらでも発火） |
| coupon.used | クーポン利用（注文登録でクーポンが確定したとき） |

補足:

- 発火経路は画面・API・バッチ・CSV のすべて。マスターと注文・在庫・入庫予定の CRUD は
  モデルコールバック（保存・削除と同じトランザクション）で、業務処理は各業務サービス
  （Orders::OrderAllocator / Shipping::BoxPacker / Shipping::SlipExporter / Shipping::InspectionVerifier / Shipping::BoxShipper /
  Inbound::InboundReceiver）から共通窓口の Webhooks::Dispatcher 経由で発火する。
- 注文のステータス遷移だけの更新では order.updated は発火しない
  （遷移は allocation.created などの業務イベントで通知される）。
  入庫予定も同様に、ステータス遷移だけの更新では inbound_schedule.updated は
  発火しない（遷移は inbound_schedule.received / inbound_schedule.receiving_cancelled
  で通知される）。
- 在庫の引当・出庫による内部更新（引当済み数の増減）では stock.updated は発火しない。
- sale.recorded は出荷完了で新たに売上計上した明細がある場合だけ発火する
  （価格未設定で計上明細が無い注文や、計上の再実行では発火しない）。
  返品のマイナス計上は sale.recorded ではなく return.created で通知する。
- point.expired は失効バッチだけでなく、各操作の冒頭で行う遅延失効でも発火する
  （失効した事実として通知する）。失効に伴う残高変更では customer.updated も
  従来どおり発火する。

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
      { "sales_code": "SKU-001", "product_name": "商品A", "quantity": 2 }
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
- return.created / return.cancelled / return.restocked の `data` は返品の表現
  （伝票番号、同梱注文番号の一覧、返品理由コード・名称、在庫戻し済みか）。
- sale.recorded の `data` は注文番号・顧客コード・売上日と、計上した明細
  （販売用商品CD・SKU・色・サイズ・数量・単価・税率・税抜/税額/税込）とその合計。
- point.expired の `data` は顧客コード・顧客名・失効ポイント数・失効後の残高。
- coupon 系の `data` はクーポン番号・名称・割引・期間・対象顧客コード・紐付け販売用商品CD（sales_codes）・利用件数。coupon.used の `data` は注文の表現に確定したクーポン（番号・販売用商品CD・割引額）の一覧が加わる。

## 送信と署名

- 業務更新と同じトランザクションで `webhook_deliveries` に送信予定を保存する。
  GoodJob の `WebhookDeliveryPollerJob` が毎分、送信期限を過ぎた `pending` 行を最大100件、
  15分の期限付きで原子的に claim して `WebhookDeliveryJob` を enqueue する。
  送信ジョブは claim を解除してから送信し、期限切れ claim は再取得できるため、
  queue に積まれたジョブが失われても配送を回復できる。送信処理は業務処理をブロックしない。
- リクエストヘッダー:
  - `Content-Type: application/json`
  - `X-Webhook-Event`: イベント名
  - `X-Webhook-Delivery-Id`: 配送レコードの ID（再送でも同じ ID）
  - `X-Webhook-Timestamp`: 送信時刻（Unix 秒）
  - `X-Webhook-Signature`: `sha256=<HMAC-SHA256 の hex>`
- 署名は、Webhook ごとのシークレットを鍵として、
  「`<X-Webhook-Timestamp の値>.<送信ボディ（JSON 文字列）>`」に対して計算した
  HMAC-SHA256。受信側は同じ計算を行い、署名を定数時間比較で検証すること。
  あわせてタイムスタンプが現在時刻から大きくずれていないこと（目安 5 分）も
  確かめることで、傍受したリクエストの再送（リプレイ）を拒否できる。
- タイムアウトは接続 5 秒・読み取り 10 秒。成功は HTTP 2xx。
  リダイレクトは追跡しない（3xx は失敗として扱う）。

## 送信先の制限（SSRF 対策）

- 送信先ホストが内部アドレス（プライベートIP、ループバック、リンクローカル
  （クラウドのメタデータエンドポイント 169.254.169.254 を含む）、CGNAT、
  マルチキャスト等の特殊用途アドレス）に解決される URL は登録できない。
  `localhost` 系の名前と、数値表記の IPv4（`2130706433` 等）も同じ扱い。
- 登録時に名前解決できないホストは登録できるが、送信直前に再検査し、
  内部アドレスに解決される場合や名前解決できない場合は送信を中止して
  失敗として記録する（DNS rebinding 対策）。接続は検査した IP アドレス
  そのものへ行うため、検査後に DNS 応答が差し替わっても内部へは届かない。
- 環境変数のプロキシは、解決先の検査を迂回するため送信には使わない。
- 開発時に localhost の受け口へ送りたい場合は、環境変数
  `WEBHOOK_ALLOW_PRIVATE_URLS=true` で内部アドレスを許可できる
  （既定は不許可。本番では設定しないこと）。

## リトライと履歴

- 失敗（2xx 以外の応答、ネットワークエラー、タイムアウト）した場合は
  最大 3 回まで再送する。再送間隔は広めに広げる: 1 分 → 5 分 → 30 分。
  `next_attempt_at` に次の送信期限を保存し、初回と合わせて最大 4 回試行する。
  最終失敗で配送を「失敗」とする。
- 配送ごとに送信履歴を残す（状態、試行回数、最終レスポンスコード、最終エラー、
  最終試行時刻）。試行ごとに成否・レスポンスコード・エラー内容・時刻も残る。
- 送信ジョブは配送行をロックしたまま状態を再確認して送るため、同じ配送のジョブが同時に走っても二重送信や試行番号の衝突は起きない。
- 履歴は管理画面の Webhook 詳細で確認できる。
- 詳細画面には `pending` 状態の送信待ち件数を表示する。待機中のリトライもこの件数に含む。
- 自動リトライを使い切って「失敗」になった配送は、管理画面の送信履歴から
  手動で再送できる。再送は元の配送と試行履歴を残したまま、同じペイロードの
  新しい配送を作成して送る（自動リトライも改めて行う）。
  ペイロードの `occurred_at` は元のイベント発生時刻のままで、
  署名のタイムスタンプは送信時に新しく付く。
  送信待ち・成功の配送は再送できない（成功の再送は重複通知になるため）。
