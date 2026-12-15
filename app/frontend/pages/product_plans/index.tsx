import { Head, router } from '@inertiajs/react'
import ProductPlansIndexView, { ProductPlan, ProductPlanFilters } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 状態と通信（検索・削除・ページ移動）を担当し、描画は View に委ねる
export default function ProductPlansIndex({
  product_plans,
  pagination,
  filters,
}: {
  product_plans: ProductPlan[]
  pagination: Pagination
  filters: ProductPlanFilters
}) {
  const { form, setForm, search, movePage } = useListSearch('/product_plans', filters)

  const destroy = (plan: ProductPlan) => {
    confirmAction(`商品企画「${plan.name}」を削除しますか？`, () =>
      router.delete(`/product_plans/${plan.id}`),
    )
  }

  return (
    <>
      <Head title="商品企画マスター" />
      <ProductPlansIndexView
        productPlans={product_plans}
        pagination={pagination}
        form={form}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
