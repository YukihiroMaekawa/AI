# E2Eテスト（Playwright）

ブラウザで実際に画面を操作するE2Eテストです。

## 実行方法

```bash
npm run test:e2e
```

- テスト用サーバー（test環境、ポート3101）が自動で起動します
- 実行前に `e2e/seed.rb` がテスト用DBへ初期データを投入します（全件作り直し）
- テスト内容: 商品登録、注文登録→引当、伝票表示→QR検品完了、別注文QRのNG判定

## 初回セットアップ

```bash
npm install
npx playwright install chromium
```
