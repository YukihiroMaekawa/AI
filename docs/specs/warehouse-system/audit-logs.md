# 監査ログ仕様

システムの全操作を記録し、「いつ・どの経路で・どの機能で・何を・結果はどうだったか」を後から検索できるようにする機能。サイドバーの「システム」から保存先ごとの画面を開く。

## 対象範囲

| 経路 | 対象 |
|---|---|
| 画面 | 全リクエスト（参照＝GET 系の閲覧も含む） |
| 公開API | 全リクエスト（認証失敗も含む） |
| バッチ | BatchRun で実行する各ジョブ（内部のモデル変更を含む）と、期限切れ再計算ジョブ |
| Webhook | WebhookDeliveryJob の送信試行（試行ごと） |

## 記録項目

| 項目 | 内容 |
|---|---|
| 操作日時 | ログの作成日時（created_at） |
| 経路 | 画面 / API / バッチ / Webhook |
| 機能 | ダッシュボード・倉庫・商品・同梱物設定・在庫・注文・在庫引当・箱割り・伝票出力・検品・出庫・入庫予定・バッチ・Webhook など（AuditLog::FEATURES が正） |
| 操作 | 一覧表示・詳細表示・作成・更新・削除・引当・箱割り・出庫・CSV取り込み・Webhook送信 など（AuditLog::ACTIONS が正） |
| 対象 | 対象レコードの型・ID・表示名（例: 商品 SKU-001）。削除後も辿れるよう表示名はスナップショットで保持する |
| 操作ユーザー | 画面操作のログインユーザー（名前とメールアドレス）。ユーザー削除後も読めるよう表示名を写す。公開API・バッチ・Webhook は記録なし（null） |
| IPアドレス | リクエスト時の送信元 IP。バッチ・Webhook は記録なし（null） |
| 結果 | 成功 / 失敗。HTTP ステータスコードも併せて保持する（リクエスト行のみ） |
| 変更前後の値 | 変更系の操作では項目ごとの [変更前, 変更後] を保持する |
| 付帯情報 | バッチID・Webhook配送ID・イベント名・試行回数・エラーなど、既存の履歴へ辿るためのキー |

### 変更前後の値に含めないもの

- 機微な値: Webhook シークレット、API キーなど（名前が secret / token / password / api_key を含む項目は一律除外する）
- 個人情報・本文・入力内容: 顧客・配送先の氏名/住所/電話/メール、問い合わせ本文、メール件名/本文、AIの質問・回答、バッチの payload（CSV本文全体）/ details / input / error_message、仕入先住所、Webhook URL（認証情報を含み得るため）など、モデルごとの除外宣言（audit_excluded_attributes）で落とす。詳細は各履歴画面（バッチ管理など）が正で、監査ログへ複製しない
- タイムスタンプ（created_at / updated_at）と ID

## 記録の仕組み（集約先）

記録の入口は `AuditLog.record!` に一本化し、捕捉は次の3層に集約する。入口（コントローラ・サービス）ごとにバラバラな実装はしない。

1. **コントローラ層（AuditLogging concern）**: 画面・API の全リクエストに around_action で文脈（経路・IP・機能・操作・パス）を設定する。変更行が書かれなかったリクエスト（参照、失敗した書き込み）は、リクエスト行として1件書く。
2. **モデル層（AuditLoggable concern）**: 対象モデルの作成・更新・削除を after_commit で捕捉し、変更前後の値とともに対象ごとの変更行を書く。文脈（AuditContext）がある場合だけ記録する（コンソールやサービス単体の呼び出しでは記録しない）。
3. **ジョブ**: バッチは BatchJob の外枠で文脈（経路=バッチ、付帯情報にバッチID）を張る。Webhook 送信は WebhookDeliveryJob が試行ごとに明示的に記録する。期限切れ再計算は ExpiredStockJob が実行サマリーを1件記録する。

## Elasticsearch 外部保存

- `AuditLog` の作成コミット後、GoodJob の `AuditLogExportJob` が同じ監査ログの属性を Elasticsearch に非同期保存する。Elasticsearch監査ログ画面はElasticsearchを検索し、PostgreSQL監査ログ画面はPostgreSQLを検索する。監査ログの記録処理は外部保存の完了を待たない
- 接続先は `AUDIT_LOG_ELASTICSEARCH_URL` で指定する。未設定の場合はジョブを投入せず、外部保存は無効（成功扱いにはしない）。インデックス名は `AUDIT_LOG_ELASTICSEARCH_INDEX`、既定値は `audit_logs`
- インデックスは最初の保存時に自動作成される。ドキュメントIDは監査ログID。`created_at` / `updated_at` は `date`、`channel` / `feature` / `action` / `result` / `user_label` は `keyword`。変更前後と付帯情報の文字列は `text` と `keyword` の両方で検索できる
- 対象は `audit_logs` の保存済み属性のみ。変更前後の値などは既存の監査ログと同じ除外ルールが適用され、個人情報・本文などを元レコードから追加取得しない
- 外部保存に失敗したジョブはエラーとして記録し、GoodJob 側で失敗を確認できる。PostgreSQL への監査ログ保存や本体処理には影響しない
- ローカル確認用に Docker Compose がセキュリティ無効の単一ノード Elasticsearch をポート9200で起動する

### バッチ・Webhook の二重管理を避ける考え方

監査ログは「いつ・何が・結果」の索引に徹し、詳細は既存の履歴を正とする。

- バッチの対象ごとの成否・理由はバッチ管理画面（BatchRun の details）が正。監査ログの各行は付帯情報にバッチIDを持ち、バッチ詳細へ辿れる。
- Webhook の試行詳細（レスポンス本文など）は送信履歴（WebhookDeliveryAttempt）が正。監査ログは試行ごとの結果と配送IDだけを持ち、送信履歴へ辿れる。

## 判断事項

- **監査ログ画面自身の閲覧は記録しない**。記録すると閲覧のたびにログが増えて自己参照になり、本来の監査を妨げるため。
- **失敗した操作も記録する**。バリデーションエラー・削除ガード抵触・API 認証失敗（401）など、変更が永続化されなかった書き込みは結果=失敗のリクエスト行として残す。判定は「HTTP エラー、または変更行が1件も書かれなかった書き込みリクエスト」。例外で中断して応答が返らなかったリクエストは記録されない場合がある。
- **保持期間は無期限**。自動削除はしない。
- 画面操作は操作ユーザーを記録する（authentication.md）。公開API・バッチ・Webhook はユーザーが無いため IP アドレスと経路で区別する。
- 監査ログの記録に失敗しても本来の操作は止めない（記録側は例外を握ってエラーログに残す）。

## 閲覧画面

| 画面 | パス | 検索先・条件 |
|---|---|---|
| PostgreSQL監査ログ | `/audit_logs` | PostgreSQL。日付範囲・機能・経路 |
| DynamoDB監査ログ | `/audit_logs/dynamodb` | DynamoDB。機能または操作ユーザーIDのパーティションから、新しい順。日付範囲も指定可能 |
| Elasticsearch監査ログ | `/audit_logs/elasticsearch` | Elasticsearch。全文検索に日付範囲・機能・経路を組み合わせる。Action Cable で条件一致ログを1ページ目へ配信し、一時停止・再開できる |

- PostgreSQL・Elasticsearchの一覧は新しい順、20件ごとのページネーション。DynamoDBはキー設計に沿った20件単位のカーソル検索で、次の20件へ進める。
- 絞り込み: 日付範囲（から・まで、いずれもその日全体を含む）、機能、経路。
- 各行に日時・経路・機能・操作・対象・操作ユーザー・IP・結果・変更内容（項目: 変更前 → 変更後）を表示する。バッチ由来の行からはバッチ詳細へリンクする。
- 判定・整形（ラベル解決、変更前後の整形）はバックエンド（AuditLog / AuditLogSerializer）が担い、フロントは表示のみ。
- DynamoDBはテーブルのパーティションキー（`feature`）またはGSI（`user_id-created_at-index`）を用いるため、機能または操作ユーザーIDのいずれかを必須とする。両方同時には検索できない。
- Elasticsearchは監査ログに含まれる対象・ユーザー・経路・操作・変更・付帯情報を全文検索し、機能・経路・日付条件を加えられる。
- Elasticsearch監査ログのリアルタイム配信は、Elasticsearchへの保存成功後に Action Cable で通知する。接続ユーザーには `audit_logs_elasticsearch` の参照権限が必要で、絞り込みはサーバー側で適用する。
- 外部保存先が未設定または検索に失敗した場合、各画面に未設定・接続不可の案内を表示する。空の検索結果とは区別する。
- 権限キーは `audit_logs`（PostgreSQL）、`audit_logs_dynamodb`、`audit_logs_elasticsearch` とし、それぞれ独立した画面権限で制御する。

## 外部保存（DynamoDB）

長期保存と高速検索のため、監査ログを記録するたびに同じ内容を DynamoDB へも保存する。PostgreSQL監査ログ画面はPostgreSQL、DynamoDB監査ログ画面はDynamoDBをそれぞれ検索する。将来 DynamoDB へ一本化するかは、画面の検索条件が DynamoDB でまかなえるか確認してから判断する。ローカルは DynamoDB Local で確認し、本番の考慮はしない。

- 記録は `AuditLog` の after_create_commit で `AuditLogDynamodbJob`（GoodJob）を投入して非同期に行う。応答は遅くならない。
- 外部呼び出しは `AuditLogs::DynamodbClient` に閉じる。項目の組み立ては `AuditLogs::DynamodbItem` が担う。
- 保存に失敗しても本体の処理は止めない。ジョブは最大3回試し、尽きたらエラーログに残す。投入の失敗も握ってログに残す。
- テーブル名・リージョンのどちらかが未設定なら外部保存は無効（fail-closed）。ジョブは投入せず、クライアントは成功扱いにせず例外にする。
- 属性は監査ログの全項目。個人情報・本文など既存の監査ログで除外している項目は、記録の時点で変更前後の値から除かれているため含まれない。

### キー設計

アクセスパターンは「機能別・期間別に新しい順で検索」「操作ユーザー別に新しい順で検索」の2つ。

| 対象 | 属性 | 内容 |
|---|---|---|
| パーティションキー | `feature` | 機能キー |
| ソートキー | `created_at` | `<UTC ISO8601（マイクロ秒）>#<監査ログID（20桁0埋め）>`。辞書順が時刻順になり、同一時刻の衝突を避ける |
| GSI `user_id-created_at-index` パーティションキー | `user_id`（数値） | 操作ユーザー。ユーザーが無い行（API・バッチ・Webhook）は属性を持たず GSI の対象外 |
| GSI ソートキー | `created_at` | 上と同じ |

新しい順の検索は `ScanIndexForward=false` で行う。値が無い属性（null）は保存しない。

### 環境変数

| 変数 | 用途 |
|---|---|
| `AUDIT_LOG_DYNAMODB_TABLE` | テーブル名。未設定なら外部保存は無効 |
| `AUDIT_LOG_DYNAMODB_REGION` | リージョン。未設定なら外部保存は無効 |
| `AUDIT_LOG_DYNAMODB_ENDPOINT` | 接続先。ローカルは `http://localhost:8000`（Docker Compose 内は `http://dynamodb:8000`）。AWS では未設定 |

認証情報は AWS SDK の標準（`AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY`）。DynamoDB Local は任意のダミー値でよい。テーブルは `bin/rails audit_logs:create_dynamodb_table` で作成する。
