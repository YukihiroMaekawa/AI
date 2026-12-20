import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import ProductForm, { ProductFormData, ProductVariantForm } from './form'
import type { ProductPlanOption } from './form/types'
import type { LabeledOption, ValueOption } from '../../types'

export default function ProductEdit({
  product,
  blank_variant,
  packing_types,
  packaging_sizes,
  tax_rates,
  suppliers,
  product_plans,
  venues,
  image_accept,
  box_capacity,
}: {
  product: ProductFormData & { id: number }
  blank_variant: ProductVariantForm
  packing_types: ValueOption[]
  packaging_sizes: ValueOption[]
  tax_rates: ValueOption<number>[]
  suppliers: LabeledOption[]
  product_plans: ProductPlanOption[]
  venues: LabeledOption[]
  image_accept: string
  box_capacity: number
}) {
  return (
    <div>
      <Head title="商品編集" />
      <PageTitle mb="lg">商品編集</PageTitle>
      <ProductForm
        initial={product}
        blankVariant={blank_variant}
        packingTypes={packing_types}
        packagingSizes={packaging_sizes}
        taxRates={tax_rates}
        suppliers={suppliers}
        productPlans={product_plans}
        venues={venues}
        imageAccept={image_accept}
        boxCapacity={box_capacity}
        url={`/products/${product.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
