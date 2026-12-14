# バッチ処理（ワーカー＋履歴管理）

2026-11-29 追加仕様。

- 一括処理はワーカで非同期実行する。ワーカー基盤は GoodJob（PostgreSQL、別プロセス `bundle exec good_job`、開発時は Procfile.dev の jobs プロセス、Docker では worker サービス）。
- 対象の一括処理: 一括引当、注文CSV取り込み、一括箱割り、伝票出力、入庫予定CSV取り込み、一括出庫。個別引当などの単件処理は同期のまま。
- 実行のたびに batch_runs レコードを作り、履歴とステータスを管理する。
  - 種別（kind）: bulk_allocation（一括引当）/ csv_import（注文CSV取り込み）/ box_packing（一括箱割り）/ slip_export（伝票出力）/ inbound_csv_import（入庫予定CSV取り込み）/ bulk_shipping（一括出庫）/ shortage_simulation（欠品シミュレーション）
  - ステータス: queued（待機中）→ processing（処理中）→ completed（完了）/ failed（失敗）
  - 件数: 対象・成功・失敗、明細（対象ごとの結果と理由）、エラーメッセージ、開始・終了時刻
  - CSV取り込みはCSV本文を payload に保持し、ワーカーがそこから読み込む
- ジョブは行ロックで状態を再確認し、queued のバッチだけを開始する。処理中・完了・失敗のバッチを再実行しても処理は走らない（二重投入・再実行の冪等性）。
- バッチ管理画面（一覧・詳細）から処理状況を確認できる。状態遷移（待機中→処理中→完了／失敗）は Action Cable（Redis Pub/Sub）でリアルタイムに画面へ配信される（2026-12-01 にポーリングから置き換え）。Redis は配信の中継専用で永続データは持たず、接続先は環境変数 REDIS_URL（既定 redis://localhost:6379/0）で切り替える。配信が届かない環境でも画面は初期表示データで動作する。
