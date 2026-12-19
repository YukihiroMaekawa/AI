import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import ProductsIndexView, { Product, ProductFilters } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { csvExportHref } from '../../lib/csvExportHref'
import { useListSearch } from '../../lib/useListSearch'
import type { Pagination } from '../../types'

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
  const permissions = useScreenPermissions('products')
  const { form, setForm, search, movePage } = useListSearch('/products', filters)
  const exportHref = csvExportHref('/products', filters)

  const destroy = (product: Product) => {
    confirmAction(`商品「${product.name}」を削除しますか？`, () =>
      router.delete(`/products/${product.id}`),
    )
  }

  return (
    <>
      <Head title="商品マスター" />
      <ProductsIndexView
        permissions={permissions}
        exportHref={exportHref}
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
