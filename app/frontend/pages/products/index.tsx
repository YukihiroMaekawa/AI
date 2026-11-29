import { Head, router } from '@inertiajs/react'
import { useState } from 'react'
import ProductsIndexView, { Product, ProductFilters, Pagination } from './indexView'
import { confirmAction } from '../../lib/confirm'

// コンテナコンポーネント: 状態と通信（検索・削除・ページ移動）を担当し、描画は View に委ねる
export default function ProductsIndex({
  products,
  pagination,
  filters,
}: {
  products: Product[]
  pagination: Pagination
  filters: ProductFilters
}) {
  const [form, setForm] = useState<ProductFilters>(filters)

  const search = () => {
    router.get('/products', { ...form }, { preserveState: true })
  }

  const movePage = (page: number) => {
    router.get('/products', { ...filters, page }, { preserveState: true })
  }

  const destroy = (product: Product) => {
    confirmAction(`商品「${product.name}」を削除しますか？`, () => router.delete(`/products/${product.id}`))
  }

  return (
    <>
      <Head title="商品マスター" />
      <ProductsIndexView
        products={products}
        pagination={pagination}
        filters={filters}
        form={form}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
