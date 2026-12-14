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

// ログイン中ユーザーとアクセスできる画面のメニュー（サーバー判定の結果）。
// サイドバーの描画とヘッダーのユーザー表示に使う
export type AuthProps = {
  user: { name: string; login_id: string; role_name: string }
  menu: MenuGroup[]
} | null
