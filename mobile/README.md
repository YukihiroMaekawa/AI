# 配送ドライバーアプリ

Expo / React Native のローカルアプリです。事前に車両端末マスターへ端末ID・6桁パスワード・紐付けるトラックを登録し、ドライバーマスターへドライバーID・氏名を登録してください。

```bash
cd mobile
npm install
export EXPO_PUBLIC_API_URL=http://10.0.2.2:3000
export EXPO_PUBLIC_TERMINAL_CODE=端末ID
export GOOGLE_MAPS_API_KEY=Android用のGoogle_Maps_APIキー
npx expo prebuild
npm run android
```

Androidで地図を表示するには、Google CloudでMaps SDK for Androidを有効にしたAPIキーを `GOOGLE_MAPS_API_KEY` に設定してください。iOSは端末標準のApple Mapsを使うため、Google Maps APIキーは不要です。ログイン後、現在位置を地図に表示するための位置情報許可をOSが求めます。許可しない場合は地図の代わりに「位置情報の使用が許可されていません。端末の設定で許可してください。」と表示します。許可された位置は有効なドライバーセッションで認証した `PATCH /api/v1/driver_session/location` へ送信し、管理画面の運行ダッシュボードへリアルタイム配信します。次の配送先マーカーには注文で登録した緯度・経度を使い、住所の外部ジオコーディングは行いません。

Twilio VoiceはネイティブSDKを使うためExpo Goでは動作しません。Twilio通話を使う場合は、AndroidのFirebase `google-services.json` を用意し、`app.json` の `android.googleServicesFile` にファイルパスを設定してください。iOSは実機とPushKit用APNs Push Credentialが必要です。Twilio ConsoleでAndroid/iOSのPush Credentialを作成し、Railsの `TWILIO_PUSH_CREDENTIAL_SID` に設定します。通話環境変数が未設定でもログイン・メッセージは利用できますが、アプリからの着信登録は無効です。アプリ終了時の着信通知には別途プッシュ通知の設定が必要で、今回は対象外です。

Android エミュレーターでは `10.0.2.2` が開発ホストを指します。iOS シミュレーターの場合は `EXPO_PUBLIC_API_URL=http://localhost:3000` を指定して `npm run ios` を実行してください。実機では、開発サーバーへ到達できるホストのIPアドレスを指定します。

アプリのログイン情報は `POST /api/v1/driver_sessions` へ送信され、返された24時間セッションのトークンは端末の SecureStore に保存されます。次回起動時に `GET /api/v1/driver_session` で有効性を確認します。ログイン後は「勤務管理」で勤務開始・休憩開始／終了・勤務終了を記録し、勤務開始後に出発前点検を行います。点検項目は管理画面で設定し、有効な全項目に結果を入力するまで走行中にできません。勤務時間・休憩時間・連続運転警告の計算はサーバー側です。連続運転が4時間に達するとアプリに警告が表示されます。画面操作の説明は [`docs/manual/09-driver-terminal.md`](../docs/manual/09-driver-terminal.md) を参照してください。

勤務APIは `GET /api/v1/driver_session/work_session` で現在状態を取得し、`POST /api/v1/driver_session/work_session/start`、`/break/start`、`/break/end`、`/end` で状態を更新します。`GET /api/v1/driver_session/work_session/inspection_items` から有効な点検項目を取得し、`POST /api/v1/driver_session/work_session/inspection` に全件の結果を送信します。

勤務記録と点検結果は管理画面の「業務 > ドライバー勤務・点検」で日別・月別、ドライバー別に確認できます。点検項目マスターは「マスター > 車両点検項目マスター」で管理します。

配送先は配車確定済みの訪問順で表示されます。各配送先を完了にすると、その配送先は薄く表示され、次の未完了先が地図上に示されます。管理画面とリアルタイムメッセージを送受信し、返信定型文をタップして送信できます。停止／走行状態は位置情報連携までの端末申告で、サーバーは停止中だけフリーテキスト返信を受け付けます。

Twilio通話が設定されている場合はログイン後に着信を待ち受け、管理者からの着信画面で「通話に応答」または「拒否」を押します。通話機能の環境変数とローカル接続手順はルートのREADMEを参照してください。
