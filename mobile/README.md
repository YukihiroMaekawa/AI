# 配送ドライバーアプリ

Expo / React Native のローカルアプリです。事前に車両端末マスターへ端末ID・6桁パスワード・紐付けるトラックを登録し、ドライバーマスターへドライバーID・氏名を登録してください。

```bash
cd mobile
npm install
EXPO_PUBLIC_API_URL=http://10.0.2.2:3000 \
EXPO_PUBLIC_TERMINAL_CODE=端末ID \
npm run android
```

Android エミュレーターでは `10.0.2.2` が開発ホストを指します。iOS シミュレーターの場合は `EXPO_PUBLIC_API_URL=http://localhost:3000` を指定して `npm run ios` を実行してください。実機では、開発サーバーへ到達できるホストのIPアドレスを指定します。

アプリのログイン情報は `POST /api/v1/driver_sessions` へ送信され、返された24時間セッションのトークンは端末の SecureStore に保存されます。次回起動時に `GET /api/v1/driver_session` で有効性を確認します。ログイン後は管理画面とリアルタイムメッセージを送受信し、返信定型文をタップして送信できます。停止／走行状態は位置情報連携までの端末申告で、サーバーは停止中だけフリーテキスト返信を受け付けます。位置情報は取得・送信しません。
