import { useForm } from '@inertiajs/react'
import PurchaseOrderFormView, {
  PurchaseOrderFormData,
  PurchaseOrderLineForm,
  PurchaseOrderProductOption,
  TaxRateOption,
} from './formView'
import type { LabeledOption } from '../../types'

export type {
  PurchaseOrderFormData,
  PurchaseOrderLineForm,
  PurchaseOrderProductOption,
  TaxRateOption,
} from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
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
  taxRates: TaxRateOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
}) {
  const { data, setData, post, patch, processing, errors } = useForm<PurchaseOrderFormData>(initial)

  const submit = () => {
    if (method === 'post') post(url)
    else patch(url)
  }

  // 明細の変更。商品を選んだとき、発注先が未選択で商品に既定仕入先が
  // 設定されていれば発注先へ自動補完する（補完元の判定材料はサーバーが渡す）
  const onLineChange = (
    index: number,
    field: keyof PurchaseOrderLineForm,
    value: string | number,
  ) => {
    const lines = data.lines.map((line, i) => (i === index ? { ...line, [field]: value } : line))
    if (field === 'product_id' && !data.supplier_id) {
      const product = products.find((p) => String(p.id) === String(value))
      if (product?.default_supplier_id) {
        setData({ ...data, lines, supplier_id: product.default_supplier_id })
        return
      }
    }
    setData('lines', lines)
  }

  const onAddLine = () => {
    setData('lines', [...data.lines, { product_id: '', quantity: 1, unit_price: 0, tax_rate: 10 }])
  }

  const onRemoveLine = (index: number) => {
    setData(
      'lines',
      data.lines.filter((_, i) => i !== index),
    )
  }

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
      onFieldChange={(field, value) =>
        setData(field as keyof PurchaseOrderFormData, value as never)
      }
      onLineChange={onLineChange}
      onAddLine={onAddLine}
      onRemoveLine={onRemoveLine}
      onSubmit={submit}
    />
  )
}
