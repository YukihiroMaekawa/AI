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
| dashboard.spec.ts | ダッシュボードの統計カードと直近の注文 |
| products.spec.ts | 商品マスター（容積率・配送バッジ表示、登録、検索） |
| warehouses.spec.ts | 倉庫・ロケーション・棚マスターの登録 |
| stocks.spec.ts | 在庫一覧（倉庫・商品グループ表示）、登録、引当済み数未満への変更ガード |
| orders.spec.ts | 注文登録（複数明細）、検索、CSV取り込みバッチ |
| allocations.spec.ts | 在庫引当（個別・一括バッチ・プレビュー） |
| packings.spec.ts | 箱割り（個別・一括バッチ） |
| delivery-slips.spec.ts | 配送伝票の表示とPDFダウンロード |
| inspections.spec.ts | QR検品（別注文QRのNG判定、検品完了） |
| shipments.spec.ts | 出庫登録（未検品ガード、全箱出庫で注文が出荷済に） |
| batches.spec.ts | バッチ管理（一覧と詳細） |

共通のロケータやシードデータの読み込みは `helpers.ts` にまとめています。

## 初回セットアップ

```bash
npm install
npx playwright install chromium
```
