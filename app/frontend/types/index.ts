// redirect の notice / alert。AppLayout が page.flash を受けて表示する
export type FlashData = {
  notice?: string
  alert?: string
}

// 全画面に共有される props（ApplicationController の inertia_share）。
// flash は props ではなく page.flash で別に届く
export type SharedProps = {
  auth: AuthProps
}

// サーバーが redirect 時に渡すバリデーションエラー（項目名 → メッセージ）。
// 値は文字列のことも配列のこともある（base は文字列、項目別は配列）
export type PageErrors = Record<string, string | string[] | undefined>

// サーバーが判定した取扱バッジ（ラベルと色）。フロントは表示だけを行う
export type HandlingBadge = {
  label: string
  color: string
}

// サーバーの labeled_options（セレクトボックス等の選択肢）の共通型
export type LabeledOption = {
  id: number
  label: string
}

// サーバーの value/label 形式の選択肢（ステータス・区分・集計方法など）の共通型
export type ValueOption<Value = string> = {
  value: Value
  label: string
}

// 一覧のページング情報（サーバーの Pagination concern が返す形）の共通型
export type Pagination = {
  page: number
  total_pages: number
  total_count: number
}

// サーバーが判定したステータスと表示ラベルの組。
// フロントは status の値で業務判定をせず、ラベルと色の表示だけに使う
export type StatusInfo = {
  status: string
  status_label: string
}

// サイドバーメニューの1項目（サーバーの ScreenCatalog が組み立てる）
export type MenuItem = {
  screen: string
  label: string
  title: string
  href: string
}

export type MenuGroup = {
  group: string
  items: MenuItem[]
}

// 画面ごとの操作権限（参照・追加・編集・削除。サーバー判定の結果）。
// ボタンの表示可否にだけ使い、実際の可否はサーバーが強制する
export type ScreenPermissions = {
  read: boolean
  create: boolean
  update: boolean
  destroy: boolean
}

// ログイン中ユーザーと参照できる画面のメニュー、画面ごとの操作権限
// （サーバー判定の結果）。サイドバーの描画とヘッダーのユーザー表示、
// 操作ボタンの表示可否に使う
export type AuthProps = {
  user: { name: string; email: string; role_name: string }
  menu: MenuGroup[]
  permissions: Record<string, ScreenPermissions>
} | null
