# E2Eテスト（Playwright）

ブラウザで実際に画面を操作するE2Eテストです。画面単位に spec ファイルを分割しています。
コードルール6条目により、E2Eはハッピーパスのみとし、異常系・境界条件はRSpecで担保します。

## 実行方法

```bash
npm run test:e2e
```

- テスト用サーバー（test環境、ポート3101）が自動で起動します
- 前提: ローカルで PostgreSQL と Redis が起動していること
  （バッチ進捗の Action Cable 配信に Redis を使うため、Redis が無いと
  ワーカー連動specやバッチ完了待ちが失敗します）
- ワーカー連動specは GoodJob ワーカーを自分で起動します（手動起動は不要）
- 実行前に `e2e/seed.rb` がテスト用DBへ初期データを投入します（全件作り直し）
- ファイル単位でも実行できます: `npx playwright test -c e2e/playwright.config.ts e2e/orders.spec.ts`
- ワーカー連動の `worker-batches.spec.ts` は、他のspecが開始したバッチ・Webhook配送を
  ワーカーが処理して共有DBの状態を変えないよう、project依存で全specの最後に実行されます。
  単体で回す場合は依存を外してください:
  `npx playwright test -c e2e/playwright.config.ts e2e/worker-batches.spec.ts --no-deps`
- 各specは自分でデータを作って検証し、実行順や他specの後片付けに依存しません。
  集計値そのものの正しさはRSpecで担保し、E2Eでは表示を確認します

## テスト内容

| ファイル | 内容 |
|---|---|
| dashboard.spec.ts | ダッシュボードの統計カード・ステータス内訳の表示と直近の注文 |
| products.spec.ts | 商品マスター（ツアー・販売単位・座席・チケット企画・公演商品の登録、抽選申込から座席割当つき発券・入場チェックイン、公演別入場者数、CSV取り込みバッチ、検索） |
| warehouses.spec.ts | 倉庫・ロケーション・棚マスターの登録、棚QRラベル |
| trucks.spec.ts | トラックマスター（写真付き登録・編集・状態と倉庫の絞り込み・削除） |
| stocks.spec.ts | 在庫一覧（倉庫・SKUグループ表示）、登録 |
| orders.spec.ts | 注文登録（顧客選択・複数明細）、検索、CSV取り込みバッチ |
| payment-receipts.spec.ts | 入金一覧の表示と絞り込み |
| customers.spec.ts | 顧客マスター（登録・詳細・編集）、ポイント増減申請の承認、注文への顧客紐付け |
| inbound-schedules.spec.ts | 仕入先マスターと入庫予定の登録・編集・削除 |
| allocations.spec.ts | 在庫引当（個別・一括バッチ・プレビュー） |
| packings.spec.ts | 箱割り（個別・一括バッチ） |
| delivery-slips.spec.ts | 配送伝票の表示とPDFダウンロード |
| inspections.spec.ts | QR検品（別注文QR・別棚QRのNG判定、検品完了） |
| shipments.spec.ts | 出庫登録（全箱出庫で注文が出荷済に） |
| truck-dispatches.spec.ts | 配車最適化（出庫済み箱のトラック割り当て確定） |
| slip-exports.spec.ts | 伝票出力（一覧表示、出力バッチの開始） |
| full-flow.spec.ts | 業務フロー通し（注文作成→引当→箱割り→伝票出力→検品→出庫を画面操作で） |
| batches.spec.ts | バッチ管理（一覧と詳細） |
| webhooks.spec.ts | Webhook管理（一覧表示、新規登録） |
| webhooks-admin.spec.ts | Webhook管理（編集、削除、シークレット再発行、送信履歴） |
| worker-batches.spec.ts | ワーカー連動のバッチ完了（CSV取り込み、一括引当、一括箱割り、伝票出力） |
| audit-logs.spec.ts | 監査ログ（一覧表示、絞り込み） |
| lots.spec.ts | ロット・賞味期限（入庫時の期限登録、期限切れ表示） |
| purchase-orders.spec.ts | 発注（登録、発注書PDF、ステータス遷移） |
| returns.spec.ts | 返品（登録、在庫戻し、履歴） |
| stock-days-report.spec.ts | 在庫日数レポート（表示、期間切替） |
| stagnant-stock-report.spec.ts | 滞留在庫レポート（表示、しきい値切替） |
| abc-report.spec.ts | ABC分析（表示、期間切替、ロケーション優先順位） |
| demand-forecast-report.spec.ts | 需要予測（表示、予測期間、不足商品の絞り込み） |
| stock-transfers.spec.ts | 在庫移動（棚間の移動） |
| stock-placement-suggestions.spec.ts | 在庫配置提案を確認して棚移動 |
| ai-assistant.spec.ts | AIアシスタント（APIキー未設定時の無効表示） |
| inquiries.spec.ts | 問い合わせ管理（登録、チャット形式のやり取り、ステータス遷移） |

共通のロケータやシードデータの読み込みは `helpers.ts` にまとめています。
画面操作で作った注文の検品用QRペイロードは `payloads.rb`（rails runner）でテスト用DBから取得します。

## 初回セットアップ

```bash
npm install
npx playwright install chromium
```
