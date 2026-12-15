# 仕入先Solana USDC支払いテスト仕様（ミニマム版）

# 支払い先リスト（共通）

仕入先の支払い先は「通貨（USDT/USDC）＋アドレス」のリストで登録する。
ネットワークはアドレス形式から判定して内部にだけ持ち、画面にはチェーン名を出さない。
支払いテストは支払い先ごとのボタン1つで、共通入口
`Payments::PaymentTest.call(currency:, address:)` がネットワークごとの実装へ振り分ける。
公開API・Webhookでは `payment_destinations`（`[{ currency, address }]`）として読み書きする。
支払いアドレスの変更は監査ログに残り、支払いテストは連打防止のレート制限付き。
支払いテストの監査は、試行開始（結果「開始」）を送金前に記録し、結果を後から別行で記録する。
開始行だけあって結果行が無い場合は結果不明として扱い、再送前に着金を確認する。
外部API（RPC等）の応答は形状を検証し、想定と違う応答は例外を漏らさず失敗として返す。
送信後の失敗は、ローカルで確定させた取引ID付きで「再送前に取引IDで着金を確認」と表示する
（送金済みか分からない失敗をただの失敗として返すと二重送金の誘因になるため）。

---

仕入先への USDC 支払いの第一歩として、Solana devnet へ実際に少額送金できるかを
確認する機能。支払い予定・台帳は持たない。USDT 版
（[supplier-usdt-payment.md](./supplier-usdt-payment.md)）と同じ形。

## 仕入先マスター

- 仕入先に Solana 支払いアドレス（任意、USDT アドレスとは別項目）を登録できる。
  入れる場合は Solana アドレス形式（32バイトの Base58）のみ
- 一覧にアドレスと「USDC支払いテスト」ボタンを表示する。アドレス未登録の
  仕入先ではボタンを押せない
- 公開API（`/api/v1/suppliers`）でも `payment_destinations` として読み書きできる。
  Webhook の仕入先ペイロードにも含まれる

## 支払いテスト

- ボタンを押して確認すると、Solana devnet へ 1 USDC を送金する
- 送金先は仕入先の Solana 支払いアドレスの Associated Token Account
  （無ければ作成命令を同じトランザクションに含める）。
  送金元は全仕入先共通の擬似アドレスで、秘密鍵は環境変数
  `SOLANA_DEVNET_PRIVATE_KEY` から読む（コードやリポジトリに鍵を書かない。
  未設定なら送金せず失敗を表示する）。形式は32バイトシードの16進、
  64バイト秘密鍵の Base58、solana-keygen の JSON 配列のいずれか
- トークンは devnet のテスト用 USDC（Circle 発行、ミント
  `4zMMC9srt5Ri5X14GAgXhaHii3GnPAEERYPJgZJDncDU`、小数6桁）。価値はない
- 接続先は環境変数 `SOLANA_DEVNET_RPC_URL` で上書きでき、既定は
  `https://api.devnet.solana.com`
- 送信後は署名ステータスを最大15秒確認し、結果は画面上部の通知で表示する。
  成功時はトランザクション署名付き、失敗時は理由付き
- 実行は監査ログ（機能「仕入先」、操作「USDC支払いテスト」）に記録する。
  仕入先コード・金額・ネットワーク・トランザクション署名・結果を残し、
  アドレス自体は複製しない
- 実装は `app/services/payments/` の独立クラス群（`SolanaAddress` /
  `SolanaSigner` / `SolanaDevnetClient` / `SolanaUsdcPaymentTest`）。
  実行クラスはアドレス文字列だけを受け取り、仕入先オブジェクトに依存しない

## 準備（テスト用ウォレット）

1. テスト専用の秘密鍵を生成し、対応するアドレスを用意する
2. devnet faucet（https://faucet.solana.com）でテスト用 SOL（手数料用）を、
   Circle の devnet faucet（https://faucet.circle.com）でテスト用 USDC を
   そのアドレスへ受け取る
3. サーバーの環境変数 `SOLANA_DEVNET_PRIVATE_KEY` に秘密鍵を設定して再起動する

## 範囲外（将来）

- 支払い予定・台帳、発注との紐付け、円建て金額の換算
- メインネット送金
