import { Head } from '@inertiajs/react'
import ProductForm, { PackingTypeOption, ProductFormData } from './form'
import type { LabeledOption } from '../../types'

export default function ProductEdit({
  product,
  packing_types,
  suppliers,
  units_per_box,
}: {
  product: ProductFormData & { id: number }
  packing_types: PackingTypeOption[]
  suppliers: LabeledOption[]
  units_per_box: number | null
}) {
  return (
    <div>
      <Head title="商品編集" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">商品編集</h1>
      <ProductForm
        initial={product}
        packingTypes={packing_types}
        suppliers={suppliers}
        unitsPerBox={units_per_box}
        url={`/products/${product.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
