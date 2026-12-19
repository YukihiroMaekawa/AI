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

生トークンはアプリのOS SecureStoreに保存し、サーバーはSHA-256ダイジェストのみを保持します。位置情報の取得・送信は対象外です。

### 停止状態とメッセージ

| 操作 | メソッドとパス | 内容 |
|---|---|---|
| 状態更新 | PATCH `/api/v1/driver_session/status` | Bearerセッションの `stopped` を更新 |
| 履歴・返信定型文 | GET `/api/v1/driver_messages` | 端末の直近200件と有効なドライバー向け定型文を返す |
| 返信 | POST `/api/v1/driver_messages` | `template_id` または `content` を指定して送信 |

`stopped` は位置情報連携までの間、端末から申告する。フリーテキストの送信可否はサーバーがセッションの保存状態を見て判定し、走行中は `422 Unprocessable Entity` を返す。定型文は停止状態にかかわらず返信できる。すべてのメッセージは `truck_messages` に保存してから Action Cable の端末別ストリームへ配信する。

Action Cable接続では通常のブラウザーは署名付きログインCookie、配送アプリはWebSocketの `Sec-WebSocket-Protocol` に指定する `driver-session.<token>` で認証する。アプリからは `TruckMessagesChannel` に `vehicle_terminal_id` を渡して購読し、自分の端末のメッセージだけを受け取る。
