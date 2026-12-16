// 明細行エディタ共通の操作（行の変更・追加・削除）。
// 注文・入庫予定・発注フォームで共用する。明細1行の形はフォームごとに
// 違うためジェネリックにし、新規行の初期値は呼び出し側が newLine で渡す。
// 行変更時にフォーム側で追加処理（発注の既定仕入先の自動補完など）が
// 必要な場合は、setLines の第2引数 change（変更した行・項目・値）で判定する。

export type FormLine = {
  product_variant_id: number | string
  quantity: number
}

export type LineChange<T> = {
  index: number
  field: keyof T
  value: string | number
}

export function useLineItems<T extends object>(
  lines: T[],
  setLines: (lines: T[], change?: LineChange<T>) => void,
  newLine: () => T,
) {
  const onLineChange = (index: number, field: keyof T, value: string | number) => {
    setLines(
      lines.map((line, i) => (i === index ? { ...line, [field]: value } : line)),
      { index, field, value },
    )
  }

  const onAddLine = () => {
    setLines([...lines, newLine()])
  }

  const onRemoveLine = (index: number) => {
    setLines(lines.filter((_, i) => i !== index))
  }

  return { onLineChange, onAddLine, onRemoveLine }
}
