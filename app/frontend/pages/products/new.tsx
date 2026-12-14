import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import ProductForm, { ProductFormData } from './form'
import type { LabeledOption, ValueOption } from '../../types'

export default function ProductNew({
  product,
  packing_types,
  tax_rates,
  suppliers,
  units_per_box,
  image_accept,
  box_capacity,
}: {
  product: ProductFormData
  packing_types: ValueOption[]
  tax_rates: ValueOption<number>[]
  suppliers: LabeledOption[]
  units_per_box: number | null
  image_accept: string
  box_capacity: number
}) {
  return (
    <div>
      <Head title="商品登録" />
      <PageTitle mb="lg">商品登録</PageTitle>
      <ProductForm
        initial={product}
        packingTypes={packing_types}
        taxRates={tax_rates}
        suppliers={suppliers}
        unitsPerBox={units_per_box}
        imageAccept={image_accept}
        boxCapacity={box_capacity}
        url="/products"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
