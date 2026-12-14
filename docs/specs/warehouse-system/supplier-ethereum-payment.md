# 仕入先Ethereum USDT/USDC支払いテスト仕様（ミニマム版）

# 支払い先リスト（共通）

仕入先の支払い先は「通貨（USDT/USDC）＋アドレス」のリストで登録する。
ネットワークはアドレス形式から判定して内部にだけ持ち、画面にはチェーン名を出さない。
支払いテストは支払い先ごとのボタン1つで、共通入口
`Payments::PaymentTest.call(currency:, address:)` がネットワークごとの実装へ振り分ける。
公開API・Webhookでは `payment_destinations`（`[{ currency, address }]`）として読み書きする。
支払いアドレスの変更は監査ログに残り、支払いテストは連打防止のレート制限付き。

---

仕入先への Ethereum USDT / USDC 支払いの第一歩として、Sepolia テストネットへ
実際に少額送金できるかを確認する機能。支払い予定・台帳は持たない。
TRON USDT（[supplier-usdt-payment.md](./supplier-usdt-payment.md)）と同じ形。

## 仕入先マスター

- 仕入先に Ethereum 支払いアドレス（任意）を登録できる。入れる場合は
  Ethereum アドレス形式（0x＋16進40文字。大文字小文字が混ざる場合は
  EIP-55 チェックサム形式）のみ
- 一覧にアドレスと「Ethereum USDT」「Ethereum USDC」ボタンを表示する。
  アドレス未登録の仕入先ではボタンを押せない
- 公開API（`/api/v1/suppliers`）でも `payment_destinations` として読み書きできる。
  Webhook の仕入先ペイロードにも含まれる

## 支払いテスト

- ボタンを押して確認すると、Sepolia テストネットへ 1 USDT / 1 USDC を送金する
- 送金先は仕入先の Ethereum 支払いアドレス。送金元は全仕入先共通の擬似アドレスで、
  秘密鍵は環境変数 `ETHEREUM_SEPOLIA_PRIVATE_KEY` から読む
  （コードやリポジトリに鍵を書かない。未設定なら送金せず失敗を表示する）
- トークンは Sepolia のテスト用コントラクト。価値はない
  - USDT: `0xaA8E23Fb1079EA71e0a56F48a2aA51851D8433D0`（Aave テストネット用）
  - USDC: `0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238`（Circle 公式テストネット用）
- 接続先は環境変数 `ETHEREUM_SEPOLIA_RPC_URL` で上書きでき、既定は
  `https://ethereum-sepolia-rpc.publicnode.com`。
  接続先のチェーンIDが Sepolia（11155111）でない場合は送金しない
  （メインネット誤送信の防止）
- 送信後はレシートを最大約15秒確認し、失敗（revert）なら失敗として表示する。
  確認が間に合わなければ送信済み（着金確認中）としてハッシュを表示する
- 結果は画面上部の通知で表示する。成功時はトランザクションハッシュ付き、
  失敗時は理由付き
- 実行は監査ログ（機能「仕入先」、操作「Ethereum USDT支払いテスト」／
  「Ethereum USDC支払いテスト」）に記録する。
  仕入先コード・トークン・金額・ネットワーク・トランザクションハッシュ・
  結果を残し、アドレス自体は複製しない

## 準備（テスト用ウォレット）

1. テスト専用の秘密鍵を生成し、対応するアドレスを用意する
2. Sepolia faucet で、そのアドレスへテスト用 ETH（手数料用）を受け取る
3. テスト用 USDT は Aave faucet（テストネットモード、Sepolia）で、
   テスト用 USDC は Circle faucet（https://faucet.circle.com）で受け取る
4. サーバーの環境変数 `ETHEREUM_SEPOLIA_PRIVATE_KEY` に秘密鍵を設定して再起動する

## 範囲外（将来）

- 支払い予定・台帳、発注との紐付け、円建て金額の換算
- メインネット送金
