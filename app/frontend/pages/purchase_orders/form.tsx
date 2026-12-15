import { useLineItems } from '../../lib/useLineItems'
import { useMasterForm } from '../../lib/useMasterForm'
import PurchaseOrderFormView, {
  PurchaseOrderFormData,
  PurchaseOrderProductOption,
} from './formView'
import type { LabeledOption, ValueOption } from '../../types'

export type {
  PurchaseOrderFormData,
  PurchaseOrderLineForm,
  PurchaseOrderProductOption,
} from './formView'

// コンテナコンポーネント: useMasterForm による状態と送信を担当し、描画は View に委ねる
export default function PurchaseOrderForm({
  initial,
  suppliers,
  warehouses,
  products,
  taxRates,
  url,
  method,
  submitLabel,
}: {
  initial: PurchaseOrderFormData
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  products: PurchaseOrderProductOption[]
  taxRates: ValueOption<number>[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
}) {
  const { data, setData, errors, processing, submit, onFieldChange } = useMasterForm(
    initial,
    url,
    method,
  )

  // 明細の変更。商品を選んだとき、発注先が未選択で商品に既定仕入先が
  // 設定されていれば発注先へ自動補完する（補完元の判定材料はサーバーが渡す）。
  // 新規行の税率はサーバーが渡す税率選択肢の先頭（標準税率）を使う
  const { onLineChange, onAddLine, onRemoveLine } = useLineItems(
    data.lines,
    (lines, change) => {
      if (change?.field === 'product_id' && !data.supplier_id) {
        const product = products.find((p) => String(p.id) === String(change.value))
        if (product?.default_supplier_id) {
          setData({ ...data, lines, supplier_id: product.default_supplier_id })
          return
        }
      }
      setData('lines', lines)
    },
    () => ({ product_id: '', quantity: 1, unit_price: 0, tax_rate: taxRates[0].value }),
  )

  return (
    <PurchaseOrderFormView
      data={data}
      errors={errors}
      processing={processing}
      suppliers={suppliers}
      warehouses={warehouses}
      products={products}
      taxRates={taxRates}
      submitLabel={submitLabel}
      onFieldChange={onFieldChange}
      onLineChange={onLineChange}
      onAddLine={onAddLine}
      onRemoveLine={onRemoveLine}
      onSubmit={submit}
    />
  )
}
