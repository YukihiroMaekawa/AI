import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import ProductPlanForm, { ProductPlanFormData } from './form'

export default function ProductPlanNew({ product_plan }: { product_plan: ProductPlanFormData }) {
  return (
    <div>
      <Head title="商品企画登録" />
      <PageTitle mb="lg">商品企画登録</PageTitle>
      <ProductPlanForm
        initial={product_plan}
        url="/product_plans"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
