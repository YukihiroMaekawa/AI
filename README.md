# AI

AIに関する実験やメモを置くためのリポジトリです。
現在は倉庫管理システムを開発中です（仕様: `docs/specs/warehouse-system/`）。

## 技術スタック

- Ruby on Rails 8 + Inertia.js + React + TypeScript（Vite）
- Tailwind CSS
- PostgreSQL

## ローカル起動（Docker）

前提: Docker / Docker Compose がインストールされていること。

```bash
docker compose up --build
```

起動したら http://localhost:3000 を開いてください（Hello World 画面が表示されます）。

- web: Rails + Vite 開発サーバー（ポート 3000 / 3036）
- db: PostgreSQL 16（ポート 5432、データは Docker volume に保存）

停止は `docker compose down`、データごと消す場合は `docker compose down -v` です。

## ドキュメント

- [開発ルール](docs/development-rules.md) — 設計・テスト・業務ルール・運用の約束事
