// ネスト属性（accepts_nested_attributes_for）の繰り返し入力共通の操作
// （行の更新・追加・削除）。商品特性・支払い先フォームで共用する。
// useLineItems と同型だが、削除の扱いが違う: 保存済み（id あり）の行は
// 配列から外さず _destroy を立てて送信し、新規行だけ配列から除く。
// ネスト1行の形はフォームごとに違うためジェネリックにし、新規行の
// 初期値は呼び出し側が newItem で渡す。

export type NestedItem = {
  id?: number
  _destroy?: boolean
}

export function useNestedItems<T extends NestedItem>(
  items: T[],
  setItems: (items: T[]) => void,
  newItem: () => T,
) {
  const onItemChange = (index: number, patch: Partial<T>) => {
    setItems(items.map((item, i) => (i === index ? { ...item, ...patch } : item)))
  }

  const onAddItem = () => {
    setItems([...items, newItem()])
  }

  const onRemoveItem = (index: number) => {
    if (items[index].id) {
      onItemChange(index, { _destroy: true } as Partial<T>)
      return
    }
    setItems(items.filter((_, i) => i !== index))
  }

  return { onItemChange, onAddItem, onRemoveItem }
}
