import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import ProductPlanForm, { ProductPlanFormData } from './form'

export default function ProductPlanEdit({
  product_plan,
}: {
  product_plan: ProductPlanFormData & { id: number }
}) {
  return (
    <div>
      <Head title="商品企画編集" />
      <PageTitle mb="lg">商品企画編集</PageTitle>
      <ProductPlanForm
        initial={product_plan}
        url={`/product_plans/${product_plan.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
