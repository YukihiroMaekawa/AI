import { Head } from '@inertiajs/react'
import ProductForm, { PackingTypeOption, ProductFormData } from './form'

export default function ProductNew({
  product,
  packing_types,
  units_per_box,
}: {
  product: ProductFormData
  packing_types: PackingTypeOption[]
  units_per_box: number | null
}) {
  return (
    <div>
      <Head title="商品登録" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">商品登録</h1>
      <ProductForm
        initial={product}
        packingTypes={packing_types}
        unitsPerBox={units_per_box}
        url="/products"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
