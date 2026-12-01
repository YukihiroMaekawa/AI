// 明細行エディタ共通の操作（行の変更・追加・削除）。
// 注文フォームと入庫予定フォームで共用する。明細1行の形は両フォームで共通。

export type FormLine = {
  product_id: number | string
  quantity: number
}

export function useLineItems(lines: FormLine[], setLines: (lines: FormLine[]) => void) {
  const onLineChange = (index: number, field: keyof FormLine, value: string | number) => {
    setLines(lines.map((line, i) => (i === index ? { ...line, [field]: value } : line)))
  }

  const onAddLine = () => {
    setLines([...lines, { product_id: '', quantity: 1 }])
  }

  const onRemoveLine = (index: number) => {
    setLines(lines.filter((_, i) => i !== index))
  }

  return { onLineChange, onAddLine, onRemoveLine }
}
