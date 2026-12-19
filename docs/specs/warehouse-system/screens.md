# 画面仕様

共通: ログイン必須（ログイン画面は /login）。画面ごとのアクセス権限はロールで判定し、
権限の無い画面はサイドバーで非表示、サーバー側でも403を返す（authentication.md）。
対象画面の正は `ScreenCatalog`（全58画面）で、サイドバー構成と対応する。
全画面日本語。一覧は20件ごとのページネーションを基本とする。

## 1. 商品マスターメンテナンス画面

### 1.1 商品一覧（/products）

- 表示項目: 商品コード、商品名、商品企画、商品特性の一覧（画像サムネイル、販売用商品CD / SKU、色・サイズ、カテゴリ・重量・梱包区分・容積率・販売金額・既定仕入先、配送／取扱／クーポン／定期配送可バッジ）
- 検索: 商品コード・販売用商品CD・SKU（部分一致）、商品名（部分一致）、カテゴリ（部分一致）、割れ物のみ、危険物のみ、クーポン対象のみ
- 操作: 新規登録ボタン、CSV取り込みボタン（/products/import、追加権限）、CSVダウンロードボタン（/products/export、参照権限。現在の検索条件で全件）、行ごとの編集・削除
- 削除時は確認ダイアログを表示。注文・在庫・入庫予定・発注が存在する商品は削除できず、その旨を表示する
- CSV取り込み・書き出しの形式は csv-import.md / csv-export.md の商品CSVを参照

### 1.2 商品登録・編集（/products/new, /products/:id/edit）

- 入力項目: 商品コード（編集時は変更不可）、商品名、商品企画（任意）。商品特性は繰り返し入力で1件以上必須（販売用商品CD、SKU、色、サイズ、販売金額（税抜・任意）、消費税率、商品画像）。特性ごとに商品戸籍（カテゴリ、重量、梱包区分、容積率、メール便／クール便／割れ物／危険物／クーポンフラグ／定期配送可否、在庫下限数、既定仕入先）を入力する
- クーポンが紐付いている間はクーポンフラグを外せない（coupons.md）
- バリデーションエラーは項目ごとに表示する
- 商品コード重複時は「商品コードはすでに使用されています」と表示する

## トラックマスター画面（/trucks）

- 一覧表示項目: 写真サムネイル、車両番号、ナンバー、車種、積載量、所属倉庫、状態、車検期限
- 状態（稼働中・整備中・休車）と所属倉庫で絞り込める。状態の表示ラベルと選択肢はサーバーから受け取る
- 登録・編集項目: 車両番号、ナンバー、車種、積載量、所属倉庫、状態、車検期限、トラック写真
- 車両番号は一意で、登録後の更新を受け付けない。写真はActive Storageで1枚、PNG / JPEG / GIF / WebP形式かつ5MB以下
- 操作: 登録・編集・削除。車両が所属する倉庫は削除できない

## 車両端末・ドライバー画面

- `/vehicle_terminals`: 端末ID、紐付けるトラック、6桁パスワードを登録・更新・削除する。パスワードは作成時必須、編集時は入力がある場合のみ更新し、一覧・フォーム props・監査ログに平文やハッシュを表示しない
- `/drivers`: 任意の一意なドライバーID、氏名、電話番号を登録・更新・削除する
- 両画面ともScreenCatalogの画面単位CRUD権限で制御し、画面操作を監査ログへ記録する
- Expoアプリは端末IDを起動環境で指定し、ドライバーIDと端末パスワードで `POST /api/v1/driver_sessions` にログインする。成功後に返すBearerトークンは24時間有効。起動時は `GET /api/v1/driver_session` でセッションを確認する（詳細は driver-sessions.md）
- `/admin_message_templates` と `/driver_message_templates`: 管理者送信・ドライバー返信の定型文を別画面でCRUD管理する
- `/truck_messages`: 端末を選び、管理者向け定型文またはフリーテキストを送信し、端末との履歴をリアルタイムで確認する。画面単位のCRUD権限を適用する

## 2. ロケーションマスター画面（/locations）

- 一覧表示項目: ロケーションコード、名称、棚の数
- 操作: 登録・編集・削除（削除時は確認ダイアログ、棚が存在する場合は削除不可）

## 3. 棚マスター画面（/shelves）

- 一覧表示項目: ロケーション（コード + 名称）、棚コード、名称
- ロケーションで絞り込み表示ができる
- 操作: 登録・編集・削除（削除時は確認ダイアログ、在庫が存在する場合は削除不可）
- 登録・編集では所属ロケーションを選択する

## 4. 在庫画面（/stocks）

- 倉庫 × SKUごとにグルーピングして表示する。例:

```
メイン倉庫 / 商品A（SKU SKU-001） 合計 30個
  ロケA001 第1倉庫 / 棚001 : 10個
  ロケA001 第1倉庫 / 棚002 : 20個
```

- 表示項目には在庫数に加えて引当済み数と引当可能数（在庫数 − 引当済み数）、ロット番号・賞味期限・期限切れ数を含める
- 検索: 商品コード・販売用商品CD・SKU（部分一致）、商品名（部分一致）、倉庫・ロケーション（選択式）
- 操作: 在庫登録（SKUと棚を選択し数量を入力）、数量の編集、削除（確認ダイアログあり）、在庫移動（/stock_transfers/new）、廃棄（/stocks/:id/disposal/new）、CSVダウンロード（現在の検索条件で全件、形式は csv-export.md）
- 在庫はロット（SKU × 棚 × 賞味期限）単位。同じロットの在庫が既にある場合は、そのロットへ合算する

## 4-1. 在庫移動台帳画面（/stock_movements）

- 在庫数量が変わるたびに記録された台帳を、新しい順に一覧表示する（参照専用）
- 表示項目: 日時、種別（入庫・入庫取消・出庫・返品戻し・廃棄・棚移動（出／入）・在庫登録・在庫調整・棚卸し）、商品（SKU）、棚、ロット、増減、変更後在庫数、関連（入庫予定番号・伝票番号・廃棄理由など）
- 検索: SKU・商品名（部分一致）、種別（選択式）、日付範囲
- 権限は画面キー `stock_movements` の参照権限で判定する

## 4-2. 棚卸し画面（/stocktakings、/stocktakings/:id）

- 倉庫単位の棚卸し。一覧で倉庫を選んで開始すると、開始時点のその倉庫の在庫（数量0のロットも含む）が明細に並ぶ。開始後に増えた在庫は対象に含まれない
- 明細ごとに実数を入力して保存すると、帳簿数との差異（実数−帳簿数）が表示される。確定前は在庫に触らない
- 確定すると差異を現在の在庫数へ反映し、在庫移動台帳にも「棚卸し」として記録する。全明細の実数入力が必須で、反映後の在庫数が引当済み数を下回る場合・0未満になる場合は確定できない
- 棚卸し中だけ実数入力・確定・取消ができる。確定済み・取消済みは参照のみ
- 権限は画面キー `stocktakings` で判定する（参照=一覧・詳細、追加=開始、編集=実数入力・確定・取消）

## 5. 在庫引当画面（/allocations、/orders/:id/allocation）

- 引当一覧（/allocations）には未出荷と引当済みの注文が表示され、個別引当・一括引当（バッチ）と引当取消ができる
- 引当プレビュー（/orders/:id/allocation）は注文一覧の「引当」ボタンからも開く（未出荷の注文のみ）
- 注文情報（注文番号、販売用商品CD、個数、出荷先、配送予定日）を表示する
- 引当予定の内訳をプレビュー表示する: ロケーション・棚ごとに、在庫数、引当済み数、引当可能数、今回の引当数。按分は FEFO（賞味期限の早い順 → 同期限ならロケーションコード、棚コードの昇順、期限なしは最後尾）
- 「引当を確定する」で引当が保存され、注文ステータスが「引当済」になる
- 引当可能数の合計が個数に満たない場合はエラーを表示し、確定できない
- 引当済みの注文では引当明細（確定した内訳）が表示され、「引当を取り消す」で取り消せる

## 6. 配送伝票画面（/shipment_boxes/:shipment_box_id/delivery_slip）

- 箱割り済みの注文について、箱（伝票）単位で開く（注文一覧や箱割り画面の伝票番号から）
- 表示項目: 伝票番号、注文番号、業者、お届け先（氏名・住所・電話番号）、配送予定日
- 引当明細の一覧: SKU、商品名、色・サイズ、ロケーション、棚、数量、QRコード（明細ごと）
- 「PDFをダウンロード」ボタンで同じ内容のPDFを取得できる
- 「検品する」ボタンで検品画面へ進む

## 7. 検品画面（/shipment_boxes/:shipment_box_id/inspection）

- 引当明細の一覧が表示され、検品済みの明細にはチェックが付く
- ①伝票QR、②棚QR の順にカメラで読み取る（対応しない環境ではコードを手入力する）。伝票QRで対象明細が特定され、棚QRと照合して OK / NG を表示する
- 棚QRの内容は `SHELF1:倉庫コード:ロケーションコード:棚コード`。棚マスターの「棚QRラベル」ページ（/shelves/qr_labels）で全棚分を表示・印刷できる
- OKになった明細は検品済みとして記録される。全て検品済みになると「検品完了」と表示される

## 8. 注文一覧画面

### 8.1 注文一覧（/orders）

- 表示項目: 注文番号、顧客、販売用商品CD + 商品名、個数、金額（税込・クーポン割引後。販売金額未設定の販売用商品CDを含む注文は「未設定」）、使用／付与ポイント、支払い方法、決済状態（カード未登録／カード登録済み／与信済み／決済済み／決済失敗。クレジットカード以外は「対象外」）、入金（決済成功時のみ）、出荷先（氏名）、配送予定日、ステータス
- 検索: 注文番号（部分一致）、顧客（選択式）、販売用商品CD（選択式）、出荷先名（部分一致）、
  配送予定日（開始日〜終了日）、ステータス（選択式）
- 操作: 個別登録ボタン、CSV取り込みボタン、CSVダウンロードボタン（現在の検索条件で全件、形式は csv-export.md）、行ごとの編集（未出荷のみ表示）・削除（未出荷・キャンセルのみ表示）、クレジットカード注文のカード登録ボタン（Stripe Checkoutへ遷移。キー未設定時は無効表示）
- 削除時は確認ダイアログを表示する
- 配送予定日を過ぎても未出荷の注文は、配送予定日セルに「遅延 N 日」の警告バッジを表示する（判定と日数はサーバー側が算出する。仕様は stories/orders.md の「遅延アラート」を参照）

### 8.2 注文登録・編集（/orders/new, /orders/:id/edit）

- 入力項目: 注文番号、顧客（必須。登録後は変更不可）、使用ポイント（未出荷の間だけ変更可。顧客選択時に残高・期限が近いポイント・最短の有効期限・利用可能上限・付与見込みを表示し、「全額利用」で上限を入力できる）、明細（販売用商品CD × 個数の複数行。行の追加・削除可）、出荷先氏名、出荷先住所、
  出荷先電話番号（任意）、配送予定日、配送業者（選択式）、支払い方法（必須。クレジットカード／銀行振込／代金引換／コンビニ決済）。クレジットカードの場合は登録直後にカード登録（Stripe Checkout、1円与信→即時取消）へ進み、全て出庫後にバッチで決済する。編集画面には「カード決済履歴・入金」を表示する。ステータスは表示のみで、業務フロー（引当・箱割り・出庫・返品）で遷移する。編集は未出荷の注文のみ可能で、それ以外はサーバー側でも変更を受け付けない
- クーポン対象の明細は、登録時点で有効なクーポンが確定して割引が金額に反映される。対象外・利用済みの場合は理由を表示して登録できない（coupons.md）
- バリデーションエラーは項目ごとに表示する
- 注文番号重複時は「注文番号はすでに使用されています」と表示する
- 編集画面では明細ごとの単価（注文時点のスナップショット）・税率・金額と、小計・消費税の内訳・クーポン割引・合計（税込・割引後）を表示する

### 8.3 CSV取り込み（/orders/import）

- CSVファイルを選択して取り込み実行（バッチ処理で実行される）
- 実行後はバッチ詳細画面へ移動し、結果（成功件数、エラー行の行番号と理由）を表示する
- 取り込み用テンプレートのダウンロードリンクを置く
- 形式の詳細は csv-import.md

### 8.4 入金一覧（/payment_receipts）

- 表示項目: 入金元の一意キー、注文番号、入金額、入金日、支払い方法、照合状態、不一致理由
- 支払い方法・入金日（開始・終了）・照合状態で絞り込む
- 取り込み時にサーバー側で注文番号、注文の税込合計、支払い方法、既存の手入金を照合する。判定とラベルの正は `PaymentReceipt`
- 注文が無い行は「未照合」、手入金済み・金額違い・支払い方法違いは理由付きの「不一致」として残す
- 注文が存在する行の注文番号から注文編集画面へ移動できる
- 参照専用。画面キー `payment_receipts` の参照権限でアクセスを制御する

## 9. その他の画面

詳細な仕様は各機能の仕様書を参照してください。

| 画面 | パス | 仕様書 |
|---|---|---|
| ログイン | /login | authentication.md |
| ダッシュボード | / | 在庫アラート・期限接近アラート・遅延アラートを含む集計（stories/orders.md、stories/products.md） |
| 顧客マスター | /customers | customers-points.md |
| 商品企画 | /product_plans | data-model.md |
| クーポン | /coupons | coupons.md |
| 倉庫マスター | /warehouses | stories/warehouses.md |
| トラックマスター | /trucks | data-model.md |
| 車両端末マスター | /vehicle_terminals | data-model.md |
| ドライバーマスター | /drivers | data-model.md |
| 管理者向け定型文 | /admin_message_templates | driver-sessions.md |
| ドライバー向け定型文 | /driver_message_templates | driver-sessions.md |
| トラック端末メッセージ | /truck_messages | driver-sessions.md |
| 仕入先マスター | /suppliers | inbound-schedules.md（締め日は billing.md） |
| 廃棄理由マスター | /disposal_reasons | lots.md |
| 返品理由マスター | /return_reasons | returns.md |
| 返品登録 | /shipment_boxes/:shipment_box_id/return/new | returns.md |
| 返品履歴 | /shipment_returns | returns.md |
| 箱割り | /packings | stories/box-packing.md |
| 伝票出力 | /slip_exports | stories/slip-export.md |
| ピッキングリスト | /slip_exports/:id/picking_list | stories/slip-export.md |
| 出庫登録 | /shipments、/shipment_boxes/:shipment_box_id/shipment | stories/shipments.md |
| 入庫予定 | /inbound_schedules | inbound-schedules.md |
| 発注 | /purchase_orders | purchase-orders.md |
| 在庫移動 | /stock_transfers/new | stock-transfers.md |
| 在庫移動台帳 | /stock_movements | data-model.md |
| 棚卸し | /stocktakings | data-model.md |
| 欠品シミュレーション | /shortage_simulations | stories/shortage-simulation.md |
| 在庫日数レポート | /stock_days_report | stories/stock-days-report.md |
| 滞留在庫レポート | /stagnant_stock_report | stories/stagnant-stock-report.md |
| ABC分析 | /abc_report | stories/abc-analysis.md |
| 売上管理 | /sales_report | sales.md |
| 需要予測 | /demand_forecast_report | stories/demand-forecast.md |
| 出荷レポート | /shipment_report | sales.md |
| 請求管理 | /supplier_payment_notices | billing.md |
| ポイントレポート | /point_report | customers-points.md |
| ポイント増減申請 | /point_adjustment_requests | customers-points.md |
| 返品理由集計 | /return_reason_report | returns.md |
| 問い合わせ管理 | /inquiries | inquiries.md |
| 問い合わせ分析 | /inquiry_report | inquiries.md |
| メール通知 | /customer_mails | customer-mails.md |
| バッチ管理 | /batch_runs | stories/batch-runs.md（入金CSVの失敗行再取り込みを含む） |
| Webhook管理 | /webhooks | webhooks.md |
| AIアシスタント | /ai_assistant | ai-assistant.md |
| AI定期レポート | /ai_weekly_reports | ai-assistant.md |
| PostgreSQL監査ログ | /audit_logs | audit-logs.md |
| DynamoDB監査ログ | /audit_logs/dynamodb | audit-logs.md |
| Elasticsearch監査ログ | /audit_logs/elasticsearch | audit-logs.md |
| ユーザー管理 | /users | authentication.md |
| ロール権限 | /roles | authentication.md |

### 返品理由集計（/return_reason_report）

- 返品登録日を期間指定し、期間内に登録された返品を対象とする
- 理由別に返品件数・税込金額・全返品に対する割合を表示する。登録済みの理由は該当なしでも0件で表示する
- 商品別に商品名・SKU・返品件数・税込金額を表示する（返品売上がある商品は計上時点のスナップショットを使う）
- 集計結果をCSVでダウンロードできる。画面は参照専用で、返品登録・取消・在庫戻しは返品履歴から行う
