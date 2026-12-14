import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import ProductForm, { ProductFormData } from './form'
import type { LabeledOption, ValueOption } from '../../types'

export default function ProductEdit({
  product,
  packing_types,
  tax_rates,
  suppliers,
  units_per_box,
  image_accept,
}: {
  product: ProductFormData & { id: number }
  packing_types: ValueOption[]
  tax_rates: ValueOption<number>[]
  suppliers: LabeledOption[]
  units_per_box: number | null
  image_accept: string
}) {
  return (
    <div>
      <Head title="商品編集" />
      <PageTitle mb="lg">商品編集</PageTitle>
      <ProductForm
        initial={product}
        packingTypes={packing_types}
        taxRates={tax_rates}
        suppliers={suppliers}
        unitsPerBox={units_per_box}
        imageAccept={image_accept}
        url={`/products/${product.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
