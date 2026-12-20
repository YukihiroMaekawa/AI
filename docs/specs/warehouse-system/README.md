# 注文管理システム 仕様書（SDD）

このディレクトリは注文管理システムの仕様駆動開発（SDD）ドキュメント一式です。
実装はこの仕様を正とし、仕様変更はこのディレクトリの変更PRを先に出します。

## ドキュメント構成

| ファイル | 内容 |
|---|---|
| [requirements.md](./requirements.md) | 要件定義（目的・スコープ・機能要件・非機能要件） |
| [data-model.md](./data-model.md) | データモデル（商品・注文の項目、制約、列挙値） |
| [er-diagram.md](./er-diagram.md) | ER図（全体図と領域ごとの図。`db/schema.rb` から `generate_er_diagram.mjs` で生成） |
| [driver-sessions.md](./driver-sessions.md) | 車両端末・ドライバーマスターとモバイルログインAPI |
| [driver-sessions.md](./driver-sessions.md) | Twilio Voice通話、アクセストークン、Webhook、通話履歴 |
| [screens.md](./screens.md) | 画面仕様（ログイン、マスター、顧客、クーポン、在庫・在庫配置提案・在庫移動台帳・棚卸し、注文・支払い方法、引当、伝票、検品、出庫、売上、請求管理、AI、ユーザー・ロールなど） |
| [csv-import.md](./csv-import.md) | CSV一括取り込み仕様 |
| [payment-imports.md](./payment-imports.md) | 入金CSVの定期取り込み、注文照合、再実行 |
| [csv-export.md](./csv-export.md) | CSVエクスポート仕様（注文・在庫・入庫予定・商品） |
| [api-orders.md](./api-orders.md) | 注文API仕様（外部システム連携） |
| [api-masters.md](./api-masters.md) | マスターAPI仕様（商品・倉庫・ロケーション・棚・仕入先・顧客、外部システム連携） |
| [api-inbound.md](./api-inbound.md) | 入庫予定API仕様（外部システム連携） |
| [api-stocks.md](./api-stocks.md) | 在庫照会API仕様（SKUで引当可能数、倉庫別内訳、外部システム連携） |
| [webhooks.md](./webhooks.md) | Webhook仕様（業務イベントの通知、外部システム連携） |
| [audit-logs.md](./audit-logs.md) | 監査ログ仕様（全操作の記録と検索） |
| [inbound-schedules.md](./inbound-schedules.md) | 入庫予定仕様（仕入先マスター、入庫予定、入庫確定・取消） |
| [supplier-usdt-payment.md](./supplier-usdt-payment.md) | 仕入先USDT支払いテスト仕様（テストネット送金確認、ミニマム版） |
| [supplier-ethereum-payment.md](./supplier-ethereum-payment.md) | 仕入先Ethereum USDT/USDC支払いテスト仕様（Sepolia送金確認、ミニマム版） |
| [supplier-solana-usdc-payment.md](./supplier-solana-usdc-payment.md) | 仕入先Solana USDC支払いテスト仕様（devnet送金確認、ミニマム版） |
| [purchase-orders.md](./purchase-orders.md) | 発注仕様（入庫予定とは別管理、単価・金額・税、発注書PDF、商品戸籍の既定仕入先） |
| [stock-transfers.md](./stock-transfers.md) | 在庫移動仕様（棚の在庫を別の棚へ移す） |
| [stock-placement-suggestions.md](./stock-placement-suggestions.md) | 在庫配置提案仕様（出荷実績に基づく棚移動提案と確認後の実行） |
| [lots.md](./lots.md) | ロット・賞味期限管理仕様（ロット自動採番、FEFO引当、期限切れワーカー、廃棄） |
| [returns.md](./returns.md) | 返品仕様（出荷済みの箱単位、理由はマスター管理、ステータス連動） |
| [inquiries.md](./inquiries.md) | 問い合わせ管理仕様（画面登録のみ、チャット形式のやり取り、固定分類、注文紐付け） |
| [customers-points.md](./customers-points.md) | 顧客管理・ポイント仕様（顧客マスター、注文必須紐付け、利用・付与・返還と台帳） |
| [customer-mails.md](./customer-mails.md) | 顧客メール通知仕様（セグメント抽出、選択送信、送信履歴、letter_opener） |
| [billing.md](./billing.md) | 請求管理仕様（仕入先への支払い。仕入先ごとの締め日で期間の仕入れを集計し支払い通知を発行） |
| [sales.md](./sales.md) | 売上管理仕様（出荷完了時の明細単位計上、返品マイナス計上、期間別・販売用商品CD別・顧客別集計） |
| [stories/demand-forecast.md](./stories/demand-forecast.md) | 需要予測仕様（SKU別予測、発注目安、売上実績、CSV） |
| [truck-fleet-forecast.md](./truck-fleet-forecast.md) | トラック過不足予測と所属倉庫変更提案 |
| [authentication.md](./authentication.md) | ログイン・ユーザー・ロール権限仕様（画面ごとの操作別権限） |
| [coupons.md](./coupons.md) | クーポン設定仕様（定額・定率、期間・対象顧客、クーポン対象紐付け、注文登録時の確定と割引） |
| [ai-assistant.md](./ai-assistant.md) | AIアシスタント仕様（Gemini function calling による照会・使い方回答、グラフ・表表示、操作提案の確認後実行、能動通知、質問サジェスト、会話履歴保存、週次AI定期レポート） |
| [user-stories.md](./user-stories.md) | ユーザーストーリーと受け入れ条件、PR分割 |
| [stories/](./stories/) | 機能ごとの詳細ストーリー（商品・注文・引当・箱割り・伝票出力・検品・出庫・バッチなど） |

## 決定事項（2026-11-29、当初決定。後の変更は各仕様書が正）

依頼者から委任を受け、未確定だった点は以下で確定としました。
その後に追加・変更された機能（顧客・ポイント、クーポン、売上、問い合わせ、
メール通知、AIアシスタント、ログイン・ロール権限など）は、
上の個別仕様書を正とします。

- **画面はログイン必須**（当初は認証不要だったが、後に変更）。ユーザーは `users` テーブルで管理し、管理者ロールは全画面・全操作可・編集不可、カスタムロールは画面ごとに操作別権限（参照・追加・編集・削除、参照が前提）を設定する。詳細は authentication.md。公開APIはAPIキー認証で、画面セッションとは別
- 商品企画は販売期間を持ち、商品は商品コード・商品名のみを持つ。色×サイズごとの商品特性が販売用商品CD・SKU・販売金額を持ち、商品戸籍がカテゴリ・容積率・取扱属性などSKU単位の属性を持つ。注文は販売用商品CD単位、在庫・入庫・発注はSKU単位（2026-12-16再設計。詳細は data-model.md）
- **重量はグラム（g）単位の整数** で保持する
- **梱包区分** は 小箱 / 中箱 / 大箱 / 壊れ物（専用梱包） の4区分
- 注文には **ステータス**（未出荷 / 引当済 / 箱割り済 / 一部出荷済み / 出荷済 / 一部返品 / 全返品 / キャンセル）を持つ
- **在庫はSKU × 棚 × ロット（賞味期限）で管理する**（同じSKUが複数の保管場所に置ける）
- 倉庫・ロケーション・棚はそれぞれ **マスター画面** を持つ（階層は 倉庫 > ロケーション > 棚）
- **在庫引当を行う**（注文に対して FEFO＝賞味期限の早い順に在庫を割り当てる。詳細は lots.md）。引当では在庫数そのものは減らさず、**引当済み数** として管理する
- **在庫数の減算は出庫処理で行う**（引当済みの注文を出庫するタイミングで、引当したロケーション・棚の在庫を減らす）
- 箱割りした注文には **配送伝票** を発行する（伝票番号は箱割り時に箱ごとに自動採番、業者は注文で選択）
- 引当明細ごとに **QRコード** を伝票に載せ、検品画面で「ロケーション・棚とSKUが一致するか」を照合する
- 出荷先は **氏名・住所・電話番号（任意）** を保持する
- CSVは **UTF-8・ヘッダーあり**。エラー行はスキップし、成功分のみ取り込む（結果レポートを表示）
- 削除は **物理削除**（確認ダイアログあり）。注文が存在する商品は削除不可
- 画面は日本語、一覧は20件ごとのページネーションを基本とする

## 技術スタック

- Ruby on Rails 8 + Inertia.js + React + TypeScript（Vite）
- PostgreSQL
- Redis（Action Cable の Pub/Sub、APIレート制限、ダッシュボードのキャッシュ）
- GoodJob（バッチ処理・Webhook送信・期限切れ再計算のワーカー）
- Docker Compose（web + worker + db + redis）でローカル起動
