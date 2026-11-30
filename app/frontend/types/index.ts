export type FlashData = {
  notice?: string
  alert?: string
}

export type SharedProps = Record<string, never>

// サーバーの labeled_options（セレクトボックス等の選択肢）の共通型
export type LabeledOption = {
  id: number
  label: string
}
