import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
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
      <PageTitle mb="lg">商品編集</PageTitle>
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
