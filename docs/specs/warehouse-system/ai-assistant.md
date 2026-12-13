# AIアシスタント照会チャット仕様

## 概要

在庫・注文・入庫予定などを自然言語で照会できるチャット画面。
Google Gemini API の function calling で、読み取り専用ツールだけを
呼ばせて実データに基づく回答を生成する。業務操作（書き込み）はしない。

## 画面

- サイドバー「システム > AIアシスタント」の専用画面（`/ai_assistant`）
- 左に会話履歴一覧（直近30件、更新の新しい順）、右に選択中の会話と質問欄
- 新規会話・続きの質問・会話削除ができる。会話タイトルは最初の質問から作る
- 回答には使った照会ツール名を表示する

## 会話履歴

- `ai_conversations`（タイトル）と `ai_messages`（role: user / assistant、
  本文、失敗理由、使ったツール名）に保存する
- 認証がないため利用者区別はせず、全会話を共有する
- 質問は回答生成の前に保存する。生成に失敗しても質問と失敗理由が残り、
  履歴は壊れない
- Gemini へ渡す履歴は直近20発言まで

## 照会ツール（読み取り専用）

LLM に自由に SQL を書かせず、`AiAssistant::Tools` に定義した照会だけを
呼ばせる。結果は最大20件。集計・判定は既存モデル・サービスを再利用する。

| ツール | 内容 |
| --- | --- |
| `dashboard_summary` | 倉庫全体の概況（Reports::DashboardStats） |
| `search_stock` | 商品コード・名の部分一致で在庫数・引当済み・引当可能・期限切れ数 |
| `search_orders` | ステータス・注文番号・配送先氏名で注文照会（配送予定日順） |
| `order_detail` | 注文番号で明細と金額（単価・明細金額・税込合計）まで照会 |
| `low_stock_alerts` | 低在庫アラート（Product.low_stock_alerts） |
| `overdue_orders` | 遅延注文（Order.overdue） |
| `expiring_stock` | 賞味期限が近いロットと期限切れロット |
| `shortage_summary` | 最新の欠品シミュレーション結果 |
| `inbound_schedules` | 入庫予定一覧 |
| `purchase_orders` | 発注一覧 |
| `stock_days_report` | 在庫日数の少ない商品（Reports::StockDaysReport） |
| `stagnant_stock` | 滞留在庫（Reports::StagnantStockReport、しきい値30/60/90日） |
| `abc_analysis` | ABC分析の分類別件数・上位商品・移動提案（Reports::AbcAnalysis、期間30/90/180日） |
| `recent_returns` | 返品履歴の要約（理由別件数と直近の返品、在庫戻し状況） |
| `batch_runs` | 一括処理（バッチ）の実行状況（待機中・処理中・失敗と直近の結果） |
| `stock_disposals` | 在庫廃棄の履歴（理由別の数量と直近の廃棄） |
| `inquiries` | 問い合わせの要約（ステータス別・分類別件数と直近の一覧。発言本文・連絡先は含めない） |
| `recent_shipments` | 直近の出荷（出庫済みの伝票と注文番号・配送業者・出荷日時） |
| `webhook_deliveries` | Webhook送信の状況（送信待ち・成功・失敗の件数と直近の結果。送信先URL・ペイロードは含めない） |
| `customers` | 顧客とポイント残高・ランク・還元率・累計購入金額・注文件数・最近のポイント履歴（住所・電話・メールは含めない） |

ツール呼び出しの往復は最大5回。未知のツールや引数の不備は
例外にせず error を返し、LLM が答え直せるようにする。

## Gemini API 連携

- 呼び出しはサーバー側のみ（`AiAssistant::GeminiClient`、generateContent）
- APIキーは環境変数 `GEMINI_API_KEY`。未設定の環境では画面に無効と表示し、
  送信も受け付けない（fail-closed）
- モデルは環境変数 `GEMINI_MODEL` で上書き可能。既定は無料枠で使える
  `gemini-3.5-flash-lite`
- エラーは種類ごとに画面へ出す: 利用上限（429・無料枠）、設定不備
  （400/401/403/404）、タイムアウト、接続失敗、その他APIエラー
- タイムアウトは接続10秒・読み取り60秒・書き込み10秒。回答生成は同期実行

### 外部へ送信される情報

- 質問文と会話履歴（直近20発言）、照会ツールの結果が Gemini API へ送信される
- 照会結果には、注文の配送先氏名・住所（`order_detail`、`search_orders` 等）が
  そのまま含まれる。マスキングや除外はしない（2026-12-13に決定）
- 利用する場合は、氏名・住所を含む業務データが Google の Gemini API へ
  送信されることを前提に、APIキーを設定すること

### レート制限

- 質問の送信はIPアドレスごとに毎分10回まで（`ApiRateLimiter` 共用、
  Redis の固定ウィンドウ方式。認証がないためIPアドレスで数える）
- 超過時は質問を履歴に保存せず、再送可能までの秒数を画面に表示する
- Redis 障害時は制限をスキップして送信を通す（fail-open）

## 監査ログ・Webhook

- 機能キー `ai_assistant` で、履歴閲覧（index）と質問送信・会話削除を記録する
- 質問・回答の本文は監査ログの変更前後の値に含めない
- Webhook は不要（発火しない）

## テスト

- Gemini への HTTP はスタブし、実APIへの接続テストはしない
- ツール呼び出し→回答保存、履歴、キー未設定時の無効表示、
  エラー時の扱いを RSpec で検証する
- E2E はキー未設定時の画面表示（無効表示・送信不可）のみ
