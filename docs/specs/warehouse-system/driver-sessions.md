# 車両端末・ドライバーとアプリログイン

## マスター

- 車両端末は一意な端末ID、紐付けるトラック、6桁の数字パスワードを持つ。パスワードはbcryptでハッシュ化し、平文・ハッシュとも監査ログやレスポンスへ出さない
- ドライバーは任意の一意なドライバーID、氏名、任意の電話番号を持つ
- 両マスターは画面ごとのCRUD権限を適用し、変更を監査する。端末に紐付いたトラックは削除できない

## モバイルログインAPI

ベースURLは注文管理システムのURLです。公開APIキー認証ではなく、車両端末の6桁パスワードで認証します。

### `POST /api/v1/driver_sessions`

リクエスト:

```json
{
  "terminal_code": "TERM-001",
  "driver_code": "DRIVER-A",
  "password": "123456"
}
```

端末IDはアプリ起動時の `EXPO_PUBLIC_TERMINAL_CODE` で設定し、ログイン画面ではドライバーIDと6桁パスワードを入力します。端末ID・パスワード・ドライバーIDの組み合わせが有効なとき `201 Created` を返します。

```json
{
  "token": "一度だけ返却されるセッショントークン",
  "driver": { "code": "DRIVER-A", "name": "運転 花子" },
  "truck": { "vehicle_number": "TR-001" },
  "vehicle_terminal_id": 1,
  "stopped": false,
  "expires_at": "2026-12-20T12:00:00Z"
}
```

ログイン失敗は資格情報のどの項目が誤っているかを示さず `401 Unauthorized`、同一IPから1分に5回を超える要求は `429 Too Many Requests`（`Retry-After` ヘッダー付き）です。レート制限用Redisへ接続できない場合もログインを拒否します。成功・失敗・制限超過をAPI監査ログに記録しますが、パスワード自体は記録しません。

### `GET /api/v1/driver_session`

ログイン時に返したトークンをAuthorizationヘッダーのBearer資格情報として送信します。セッションが有効ならドライバー・トラック・期限を返し、トークンが無効または期限切れなら `401 Unauthorized` を返します。ログインセッションは発行から24時間有効です。

生トークンはアプリのOS SecureStoreに保存し、サーバーはSHA-256ダイジェストのみを保持します。アプリは前景で取得した位置をドライバーセッションで認証してサーバーへ送ります。

### 配送先一覧と完了

| 操作 | メソッドとパス | 内容 |
|---|---|---|
| 配送先一覧 | GET `/api/v1/driver_session/deliveries` | 端末に紐付くトラックの当日分を `visit_order` 順で返す |
| 配送完了 | PATCH `/api/v1/driver_session/deliveries/:visit_order/complete` | 指定訪問順の全箱に完了時刻を記録する |
| 現在位置 | PATCH `/api/v1/driver_session/location` | 有効なBearerセッションに紐づくトラックのRedis現在位置を更新し、運行管理画面へAction Cableで配信する |

一覧は確定済みの `shipment_boxes.truck_id` と `visit_order` を正とし、当日の出庫済み箱だけを配送先ごとにまとめます。配送先には氏名・住所・箱数・同梱注文すべての配送希望時間を含みます。完了操作は最初の未完了訪問先に限り、後続の訪問先を先に完了できません。無効なセッションは `401 Unauthorized`、自分のトラックに該当する訪問順が無いか順番が不正な完了操作は `404 Not Found` です。完了状態は `shipment_boxes.delivered_at` からサーバーが判定し、API操作は `driver_deliveries` の監査機能として記録します。

## 運行管理画面の位置情報

管理画面の `/truck_tracking` は、Redisの現在位置（`truck_location:<truck_id>`）とDynamoDBの移動履歴（`truck_locations`、`truck_id`＋`recorded_at`）を読み取り、トラック一覧と軌跡を表示します。トラックごとの状態ラベルはサーバーが有効なドライバーセッションと `stopped` から判定します。有効セッションが無ければ「未ログイン」、`stopped` が真なら「停止中」、それ以外は「運行中」です。

ドライバーアプリは位置情報を10秒または25メートルごとに送信します。管理画面はRedisの更新内容をAction Cableで受け取り、位置・最終更新時刻とサーバー判定の状態を反映します。軌跡はDynamoDBの `truck_locations` から引き続き取得します。

## ドライバー端末の地図

ドライバーセッションが有効になると、アプリは前景での位置情報許可を求めます。許可された場合は `expo-location` で現在位置を取得し、`react-native-maps` で端末標準の地図（iOSはApple Maps、AndroidはGoogle Maps）を表示します。位置は10秒または25メートルごとにドライバーセッションで認証してサーバーへ送り、Redisの現在位置を更新して運行管理画面へリアルタイム配信します。注文に登録された配送先緯度・経度がある場合は次の配送先マーカーを表示し、地図の範囲に現在位置と次の配送先を含めます。住所を外部のジオコーディングサービスへ送信しません。配送先は配車の `visit_order` 順に表示し、配送完了ボタンで更新すると薄く表示します。位置情報の許可がない場合は「位置情報の使用が許可されていません。端末の設定で許可してください。」と表示します。Androidでは Maps SDK for Android のAPIキーを `GOOGLE_MAPS_API_KEY` に設定してからネイティブアプリを生成します。

### 停止状態とメッセージ

| 操作 | メソッドとパス | 内容 |
|---|---|---|
| 状態更新 | PATCH `/api/v1/driver_session/status` | Bearerセッションの `stopped` を更新 |
| 履歴・返信定型文 | GET `/api/v1/driver_messages` | 端末の直近200件と有効なドライバー向け定型文を返す |
| 返信 | POST `/api/v1/driver_messages` | `template_id` または `content` を指定して送信 |

`stopped` は位置情報連携までの間、端末から申告する。フリーテキストの送信可否はサーバーがセッションの保存状態を見て判定し、走行中は `422 Unprocessable Entity` を返す。定型文は停止状態にかかわらず返信できる。すべてのメッセージは `truck_messages` に保存してから Action Cable の端末別ストリームへ配信する。

Action Cable接続では通常のブラウザーは署名付きログインCookie、配送アプリはWebSocketの `Sec-WebSocket-Protocol` に指定する `driver-session.<token>` で認証する。アプリからは `TruckMessagesChannel` に `vehicle_terminal_id` を渡して購読し、自分の端末のメッセージだけを受け取る。

## Twilio Voice通話

電話番号を使わず、管理画面ユーザーと車両端末のTwilio Client identity間を通話させます。identityは `admin-<user id>` と `terminal-<vehicle_terminal id>` です。ブラウザ用アクセストークンは1時間、端末用アクセストークンはドライバーセッションの残り時間（最大24時間）有効です。

以下の全環境変数が設定されている場合だけ通話を有効化します。1つでも未設定なら管理画面の通話ボタンを無効にし、トークンAPIとWebhookは利用不可として応答します。

- `TWILIO_ACCOUNT_SID`
- `TWILIO_API_KEY_SID` / `TWILIO_API_KEY_SECRET`
- `TWILIO_AUTH_TOKEN`
- `TWILIO_TWIML_APP_SID`
- `TWILIO_PUSH_CREDENTIAL_SID`
- `TWILIO_PUBLIC_URL`（ngrok等で公開したHTTPSベースURL）

### 管理画面トークン

`POST /trucks/:id/voice_token` はトラック画面の編集権限を要求します。指定トラックに紐付く車両端末がある場合、管理者identityのアクセストークンと着信先identityを返します。Twilio Voice SDKは `To` に着信先identityを指定して発信します。

### 端末トークン

`GET /api/v1/driver_session/voice_token` はドライバーセッションのBearerトークンを要求し、端末identity用アクセストークンを返します。モバイルVoice SDKはこれを使って着信を待ち受け、ドライバーに応答または拒否を選ばせます。

### TwiML・履歴Webhook

TwilioのTwiMLアプリVoice URLは `POST /voice_calls/incoming` に設定します。Railsは発信者の有効な管理者identityと編集権限、宛先の車両端末を検証し、端末へ接続するTwiMLを返すとともに `truck_calls` に `ringing` を記録します。`<Dial>` の完了URL `POST /voice_calls/complete` でTwilioの通話状態・時間を履歴へ反映します。どちらの入口も `X-Twilio-Signature` を検証し、未署名・不正なコールバックは拒否します。録音は行いません。

Twilio Push Credentialと端末OSの設定が必要です。アプリが終了している間の着信通知は対象外です。環境変数とngrokを使ったローカル接続手順はルートのREADMEを参照してください。
