# AI

AIに関する実験やメモを置くためのリポジトリです。
現在は注文管理システムを開発中です（仕様: `docs/specs/warehouse-system/`、操作マニュアル: `docs/manual/README.md`）。

注文管理システムは、マスター管理（倉庫・トラック・車両端末・ドライバー・ロケーション・棚・商品企画・商品・商品特性・商品戸籍・仕入先・顧客・
廃棄理由・返品理由）と顧客ポイント、注文・引当（FEFO）・箱割り・伝票出力・検品・出庫
（一括出庫を含む）・返品記録、入庫予定・入庫確定までを扱う
Webアプリケーションです。公開API・Webhook・監査ログ・バッチ処理も備えます。

## 技術スタック

- Ruby 4.0.10 / Ruby on Rails 8.1 + Inertia.js + React + TypeScript（Vite）
- Tailwind CSS v4 / Mantine
- PostgreSQL
- Redis（Action Cable の Pub/Sub、APIレート制限、ダッシュボードのキャッシュ）
- GoodJob（バッチ処理・Webhook送信・期限切れ再計算のワーカー）

## ローカル起動（Docker）

前提: Docker / Docker Compose がインストールされていること。

```bash
docker compose up --build
```

起動したら http://localhost:3000 を開いてください（ダッシュボードが表示されます）。

- web: Rails + Vite 開発サーバー（ポート 3000 / 3036）
- worker: GoodJob ワーカー（バッチ処理・Webhook送信）
- db: PostgreSQL 16（ポート 5432、データは Docker volume に保存）
- redis: Redis 7（ポート 6379、配信・キャッシュ用で永続データは持たない）
- elasticsearch: Elasticsearch 8（ポート 9200、ローカル用・シングルノード）

- dynamodb: DynamoDB Local（ポート 8000、監査ログの外部保存の確認用。データはメモリ上のみ）

### Twilio Voice 通話（ローカル確認）

通話を有効にするには、TwilioでAPIキー、Voice用TwiMLアプリ、利用する端末OSのPush Credentialを作成し、次の環境変数を設定します。未設定項目が1つでもあれば通話トークンは発行されず、管理画面の通話ボタンも無効です。

`TWILIO_PUBLIC_URL` にはngrokなどで公開したHTTPSのベースURLを設定し、TwilioのTwiMLアプリのVoice URLを `https://<公開URL>/voice_calls/incoming`（HTTP POST）にします。公開URLはTwilio Webhookの署名検証と通話完了コールバックにも使います。アカウントSID、APIキーSID／Secret、Auth Token、TwiMLアプリSID、Push Credential SIDの値を環境変数で渡してから `docker compose up --build` を実行してください。

配送アプリはExpo Goではなくネイティブ開発ビルドが必要です。AndroidはFirebaseの `google-services.json` を用意して `mobile/app.json` の `android.googleServicesFile` に指定し、iOSはPushKit用のAPNs証明書をTwilio Push Credentialに登録してください。管理画面で車両端末が紐付いたトラックの「通話」を押し、起動中のアプリでドライバーが応答します。アプリ終了時の着信通知は対象外です。手順は [`mobile/README.md`](mobile/README.md) を参照してください。

### 監査ログの DynamoDB 外部保存（ローカル確認）

docker compose の web / worker には環境変数が設定済みです。初回（および `dynamodb` 再起動後）にテーブルを作成してください。

```bash
docker compose run --rm web bin/rails audit_logs:create_dynamodb_table
```

Docker なしの場合は `docker compose up dynamodb` で DynamoDB Local だけ起動し、
`AUDIT_LOG_DYNAMODB_TABLE=audit_logs AUDIT_LOG_DYNAMODB_REGION=ap-northeast-1 AUDIT_LOG_DYNAMODB_ENDPOINT=http://localhost:8000 AWS_ACCESS_KEY_ID=local AWS_SECRET_ACCESS_KEY=local`
を設定して同じ rake タスクを実行します。キー設計は `docs/specs/warehouse-system/audit-logs.md` を参照。

### 運行管理の位置情報（ローカル確認）

運行管理画面（`/truck_tracking`）は、現在位置をRedis、軌跡をDynamoDBから読み取ります。ドライバーアプリから現在位置が届くと、Action Cableで接続中の画面へ配信されます。Redisの表示確認やDynamoDB Localへの軌跡登録は以下のとおりです。Docker ComposeではDynamoDB Localの接続先が設定済みです。テーブルは初回に作成します。

```bash
docker compose up -d
docker compose run --rm web bin/rails truck_tracking:create_dynamodb_table
docker compose exec redis redis-cli SET truck_location:1 '{"latitude":35.6812,"longitude":139.7671,"recorded_at":"2026-12-19T08:00:00Z"}'
```

軌跡を登録する場合は、AWS CLIをホストに用意し、DynamoDB Localへ書き込みます。`truck_id` は対象トラックのDB IDに置き換えてください。

```bash
AWS_ACCESS_KEY_ID=local AWS_SECRET_ACCESS_KEY=local aws dynamodb put-item \
  --endpoint-url http://localhost:8000 --region ap-northeast-1 \
  --table-name truck_locations \
  --item '{"truck_id":{"S":"1"},"recorded_at":{"S":"2026-12-19T08:00:00.000000Z"},"latitude":{"N":"35.6812"},"longitude":{"N":"139.7671"}}'
```

Redisキー接頭辞は `TRACK_LOCATION_REDIS_KEY_PREFIX`（既定 `truck_location`）、DynamoDB設定は `TRACK_LOCATION_DYNAMODB_TABLE`、`TRACK_LOCATION_DYNAMODB_REGION`、`TRACK_LOCATION_DYNAMODB_ENDPOINT` で変更できます。画面の地図は緯度経度をアプリ内で描画し、外部地図サービスへ位置情報を送信しません。Redis/DynamoDBクライアントのRSpecはモックを使います。

### 配送ドライバーアプリ（Android / iOS）

Webアプリを起動した状態で、`mobile/README.md` の手順に従ってExpoアプリを起動してください。車両端末マスターの端末IDを環境変数に設定し、アプリでドライバーIDと6桁パスワードを入力します。

ログイン後は現在位置を地図に表示します。初回の位置情報許可を求められたら許可してください。許可しない場合はアプリに案内が表示されます。Androidで地図を使う場合はGoogle Maps APIキーが必要です（設定方法は `mobile/README.md` を参照）。

停止は `docker compose down`、データごと消す場合は `docker compose down -v` です。

## ローカル起動（Dockerなし）

Ruby（`.ruby-version`）、Node.js（`.node-version`）、PostgreSQL、Redis を
用意したうえで:

```bash
bundle install
npm ci
bin/rails db:prepare
bin/dev   # vite / web（ポート 3000）/ jobs（GoodJob）をまとめて起動
```

## 主な環境変数

| 変数 | 用途 | 既定 |
|---|---|---|
| `ORDER_API_KEYS` | 公開APIの許可キー（カンマ区切り）。未設定の環境ではAPIは全て401 | （なし） |
| `REDIS_URL` | Redis の接続先（Cable・レート制限・キャッシュ） | `redis://localhost:6379/0` |
| `TRACK_LOCATION_REDIS_KEY_PREFIX` | 運行管理画面の現在位置キー接頭辞 | `truck_location` |
| `TRACK_LOCATION_DYNAMODB_TABLE` | 運行管理画面の軌跡テーブル名。未設定では履歴照会を無効化 | （なし） |
| `TRACK_LOCATION_DYNAMODB_REGION` | 運行管理画面の軌跡DynamoDBリージョン | （なし） |
| `TRACK_LOCATION_DYNAMODB_ENDPOINT` | 軌跡DynamoDBの接続先（ローカルは `http://localhost:8000`） | （なし） |
| `AUDIT_LOG_ELASTICSEARCH_URL` | 監査ログの外部保存先。未設定では外部保存を無効化 | （なし） |
| `AUDIT_LOG_ELASTICSEARCH_INDEX` | 監査ログのElasticsearchインデックス名 | `audit_logs` |
| `API_RATE_LIMIT_PER_MINUTE` | 公開APIのレート制限（APIキーごとに1分あたり） | 300 |
| `SLIP_EXPORT_DIR` | 伝票PDFの保存先フォルダ | `storage/slip_exports` |
| `GEMINI_API_KEY` | AIアシスタント照会チャット用の Gemini API キー。未設定の環境では無効表示で送信不可 | （なし） |
| `GEMINI_MODEL` | AIアシスタントで使う Gemini モデル | `gemini-3.5-flash-lite` |
| `STRIPE_SECRET_KEY` | 注文のカード登録・決済（Stripe、テストキー前提）のシークレットキー。未設定の環境ではカード登録ボタン無効・バッチ決済なし | （なし） |
| `STRIPE_WEBHOOK_SECRET` | Stripe Webhook（`/stripe/webhook`）の署名シークレット。未設定では Webhook を受け付けない | （なし） |
| `TWILIO_ACCOUNT_SID` | TwilioアカウントSID。通話設定 | （なし） |
| `TWILIO_API_KEY_SID` / `TWILIO_API_KEY_SECRET` | Twilioアクセストークンの署名キーとSecret | （なし） |
| `TWILIO_AUTH_TOKEN` | Twilio Webhook署名検証用Auth Token | （なし） |
| `TWILIO_TWIML_APP_SID` | ブラウザ／端末のVoice通話を接続するTwiMLアプリSID | （なし） |
| `TWILIO_PUSH_CREDENTIAL_SID` | 端末アプリの着信通知に使うPush Credential SID | （なし） |
| `TWILIO_PUBLIC_URL` | ngrok等のHTTPS公開ベースURL。TwiML/Webhook署名検証に使用 | （なし） |
| `TRON_TESTNET_PRIVATE_KEY` | 仕入先USDT支払いテストの送金元秘密鍵（テストネット専用）。未設定では送金不可 | （なし） |
| `TRON_TESTNET_API_URL` | TRONテストネット（Nile）の接続先 | `https://nile.trongrid.io` |
| `ETHEREUM_SEPOLIA_PRIVATE_KEY` | 仕入先Ethereum USDT/USDC支払いテストの送金元秘密鍵（テストネット専用）。未設定では送金不可 | （なし） |
| `ETHEREUM_SEPOLIA_RPC_URL` | Ethereumテストネット（Sepolia）の接続先 | `https://ethereum-sepolia-rpc.publicnode.com` |
| `SOLANA_DEVNET_PRIVATE_KEY` | 仕入先USDC支払いテストの送金元秘密鍵（devnet専用）。未設定では送金不可 | （なし） |
| `SOLANA_DEVNET_RPC_URL` | Solana devnet の接続先 | `https://api.devnet.solana.com` |
| `GCS_PROJECT` / `GCS_BUCKET` / `GOOGLE_APPLICATION_CREDENTIALS` | GCS（商品画像と入金CSV。プロジェクト／バケット／サービスアカウント鍵ファイルのパス） | （なし） |
| `PAYMENT_IMPORT_LOCAL_DIR` | 入金CSV取り込みのローカル確認用フォルダ。GCSの代わりにこのフォルダを利用（例: `tmp/payment_imports`） | （なし） |
| `ACTIVE_STORAGE_SERVICE` | 本番の画像保存先の上書き（検証用に `local` へ戻す場合） | `google` |
| `AUDIT_LOG_DYNAMODB_TABLE` | 監査ログの外部保存先 DynamoDB のテーブル名。未設定（またはリージョン未設定）の環境では外部保存は無効 | （なし） |
| `AUDIT_LOG_DYNAMODB_REGION` | 外部保存先 DynamoDB のリージョン。未設定では外部保存は無効 | （なし） |
| `AUDIT_LOG_DYNAMODB_ENDPOINT` | 外部保存先 DynamoDB の接続先（ローカルは DynamoDB Local の `http://localhost:8000`）。AWS では未設定 | （なし） |
| `WEBHOOK_ALLOW_PRIVATE_URLS` | Webhook 送信先に内部アドレス（localhost 等）を許可する。開発用 | （なし） |

## テスト・CI

- バックエンド: RSpec（`bundle exec rspec`）
- E2E: Playwright（`e2e/`、`npm run test:e2e`。前提やファイル単位の実行方法は
  [e2e/README.md](e2e/README.md) を参照）
- フロントエンドの型・lint・整形チェック: `npm run check`（tsc）、
  `npm run lint`（ESLint）、`npm run format:check`（Prettier）
- フロントエンド資産は、CIではテスト前に `bin/vite build --mode=test` で
  明示的にビルドし、テスト実行時は `VITE_RUBY_AUTO_BUILD=false` で
  autoBuild を無効化する。ローカルでも同じ形で回せる
  （ビルド済み資産があれば再ビルドなしで request spec / E2E が速くなる）
- カバレッジの下限ガード（全体: 行 95% / 分岐 92%、services / models は
  ファイル別に 行 90% / 分岐 70%）は全件実行が前提のためCIでのみ有効。
  ローカルで再現する場合は `COVERAGE_GUARD=1 bundle exec rspec`
- CI: GitHub Actions（`.github/workflows/ci.yml`）で scan_ruby（brakeman /
  bundler-audit）、lint（RuboCop）、frontend（tsc / ESLint / Prettier）、
  test（RSpec。カバレッジの下限ガード付き）、
  e2e（Playwright）の5ジョブを実行する。本番 Dockerfile のビルド確認は
  別ワークフロー（`.github/workflows/docker.yml`）で、関係ファイルの変更時と
  週次に実行する

監査ログは従来どおり PostgreSQL に保存した後、GoodJob から Elasticsearch にも非同期で保存します。Docker Compose では Elasticsearch が起動し、最初の書き込み時に既定の `audit_logs` インデックスが作成されます。Docker を使わずに起動する場合は、`AUDIT_LOG_ELASTICSEARCH_URL=http://localhost:9200` を設定してください。Elasticsearch が未設定の場合は外部保存を行いません。

## ドキュメント

- [仕様書](docs/specs/warehouse-system/README.md) — 要件・データモデル・画面・API・Webhook などの仕様一式
- [操作マニュアル](docs/manual/README.md) — 倉庫担当者向けの画面操作手順
- [配送ドライバーアプリ](mobile/README.md) — Expoアプリの起動手順
- [開発ルール](docs/development-rules.md) — 設計・テスト・業務ルール・運用の約束事

入金CSVはGCSの `bank_transfer/`、`cash_on_delivery/`、`convenience_store/` に
支払い方法別で配置します。ローカルでは `PAYMENT_IMPORT_LOCAL_DIR=tmp/payment_imports`
を設定して同じフォルダ構成のCSVを置き、`bin/rails runner 'PaymentImportScheduleJob.perform_now'`
で確認できます。CSV列やエラー行の再取り込みは
[入金データ取り込み仕様](docs/specs/warehouse-system/payment-imports.md)を参照してください。
