import type { LabeledOption, ValueOption } from '../types'

// サーバーから渡る選択肢（id + label）を NativeSelect 等の data 形式に変換する。
// placeholder を渡すと空値の選択肢を先頭に付ける。文言は画面側で決める
// （フォームは「選択してください」、絞り込みは「すべて」、未設定可は「未設定」など）。
export function selectOptions(options: LabeledOption[], placeholder?: string) {
  const data = options.map((option) => ({ value: String(option.id), label: option.label }))
  return placeholder === undefined ? data : [{ value: '', label: placeholder }, ...data]
}

// サーバーから渡る value/label 形式の選択肢に、空値の選択肢を先頭に付ける
export function valueSelectOptions(options: ValueOption[], placeholder: string) {
  return [{ value: '', label: placeholder }, ...options]
}
