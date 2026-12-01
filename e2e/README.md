# E2Eテスト（Playwright）

ブラウザで実際に画面を操作するE2Eテストです。画面単位に spec ファイルを分割しています。

## 実行方法

```bash
npm run test:e2e
```

- テスト用サーバー（test環境、ポート3101）が自動で起動します
- 実行前に `e2e/seed.rb` がテスト用DBへ初期データを投入します（全件作り直し）
- ファイル単位でも実行できます: `npx playwright test -c e2e/playwright.config.ts e2e/orders.spec.ts`

## テスト内容

| ファイル | 内容 |
|---|---|
| dashboard.spec.ts | ダッシュボードの統計カード（数値・ステータス内訳）と直近の注文 |
| products.spec.ts | 商品マスター（容積率・配送バッジ表示、登録、検索） |
| warehouses.spec.ts | 倉庫・ロケーション・棚マスターの登録、棚QRラベル |
| stocks.spec.ts | 在庫一覧（倉庫・商品グループ表示）、登録、引当済み数未満への変更ガード |
| orders.spec.ts | 注文登録（複数明細）、検索、CSV取り込みバッチ |
| inbound-schedules.spec.ts | 仕入先マスターと入庫予定の登録・編集・削除 |
| validation-errors.spec.ts | フォームのバリデーションエラー表示（注文番号・商品コードの重複、必須項目の未入力） |
| allocations.spec.ts | 在庫引当（個別・一括バッチ・プレビュー、在庫不足のエラー表示） |
| packings.spec.ts | 箱割り（個別・一括バッチ） |
| delivery-slips.spec.ts | 配送伝票の表示とPDFダウンロード |
| inspections.spec.ts | QR検品（別注文QR・別棚QRのNG判定、検品完了） |
| shipments.spec.ts | 出庫登録（未検品ガード、全箱出庫で注文が出荷済に） |
| slip-exports.spec.ts | 伝票出力（一覧表示、出力バッチの開始） |
| full-flow.spec.ts | 業務フロー通し（注文作成→引当→箱割り→伝票出力→検品→出庫を画面操作で） |
| batches.spec.ts | バッチ管理（一覧と詳細） |
| webhooks.spec.ts | Webhook管理（一覧表示、新規登録） |
| webhooks-admin.spec.ts | Webhook管理（編集、削除、シークレット再発行、送信履歴、URL形式エラー） |
| worker-batches.spec.ts | ワーカー連動のバッチ完了（CSV取り込み※失敗行含む、一括引当、一括箱割り、伝票出力） |

共通のロケータやシードデータの読み込みは `helpers.ts` にまとめています。
画面操作で作った注文の検品用QRペイロードは `payloads.rb`（rails runner）でテスト用DBから取得します。

## 初回セットアップ

```bash
npm install
npx playwright install chromium
```
