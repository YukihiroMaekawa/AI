import { Head, Link, router } from '@inertiajs/react'
import { useState } from 'react'

type Product = {
  id: number
  code: string
  name: string
  category: string
  weight_grams: number
  packing_type: string
  packing_label: string
}

type Filters = { code: string; name: string; category: string }
type Pagination = { page: number; total_pages: number; total_count: number }

export default function ProductsIndex({
  products,
  pagination,
  filters,
}: {
  products: Product[]
  pagination: Pagination
  filters: Filters
}) {
  const [form, setForm] = useState<Filters>(filters)

  const search = (e: React.FormEvent) => {
    e.preventDefault()
    router.get('/products', { ...form }, { preserveState: true })
  }

  const movePage = (page: number) => {
    router.get('/products', { ...filters, page }, { preserveState: true })
  }

  const destroy = (product: Product) => {
    if (window.confirm(`商品「${product.name}」を削除しますか？`)) {
      router.delete(`/products/${product.id}`)
    }
  }

  const inputClass = 'rounded-lg border-slate-300 px-3 py-2 shadow-sm focus:border-brand-500 focus:ring-brand-500'

  return (
    <div>
      <Head title="商品マスター" />
      <div className="mb-6 flex items-center justify-between">
        <h1 className="text-2xl font-bold tracking-tight text-slate-900">商品マスター</h1>
        <Link href="/products/new" className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 disabled:opacity-40">
          新規登録
        </Link>
      </div>

      <form onSubmit={search} className="mb-6 flex flex-wrap items-end gap-3">
        <div>
          <label className="mb-1 block text-sm">商品コード</label>
          <input
            className={inputClass}
            value={form.code}
            onChange={(e) => setForm({ ...form, code: e.target.value })}
          />
        </div>
        <div>
          <label className="mb-1 block text-sm">商品名</label>
          <input
            className={inputClass}
            value={form.name}
            onChange={(e) => setForm({ ...form, name: e.target.value })}
          />
        </div>
        <div>
          <label className="mb-1 block text-sm">カテゴリ</label>
          <input
            className={inputClass}
            value={form.category}
            onChange={(e) => setForm({ ...form, category: e.target.value })}
          />
        </div>
        <button type="submit" className="rounded-lg bg-slate-800 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-slate-700 disabled:opacity-40">
          検索
        </button>
      </form>

      {products.length === 0 ? (
        <p className="text-slate-600">
          {filters.code || filters.name || filters.category
            ? '該当する商品がありません'
            : '商品が登録されていません'}
        </p>
      ) : (
        <table className="w-full border-collapse text-left">
          <thead>
            <tr className="border-b border-slate-300 text-sm text-slate-600">
              <th className="py-2 pr-4">商品コード</th>
              <th className="py-2 pr-4">商品名</th>
              <th className="py-2 pr-4">カテゴリ</th>
              <th className="py-2 pr-4">重量（g）</th>
              <th className="py-2 pr-4">梱包区分</th>
              <th className="py-2">操作</th>
            </tr>
          </thead>
          <tbody>
            {products.map((product) => (
              <tr key={product.id} className="border-b border-slate-200">
                <td className="py-2 pr-4">{product.code}</td>
                <td className="py-2 pr-4">{product.name}</td>
                <td className="py-2 pr-4">{product.category}</td>
                <td className="py-2 pr-4">{product.weight_grams}</td>
                <td className="py-2 pr-4">{product.packing_label}</td>
                <td className="py-2">
                  <Link href={`/products/${product.id}/edit`} className="mr-3 text-sm font-medium text-brand-600 hover:text-brand-500">
                    編集
                  </Link>
                  <button onClick={() => destroy(product)} className="text-sm font-medium text-rose-600 hover:text-rose-500">
                    削除
                  </button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}

      <div className="mt-4 flex items-center gap-3 text-sm text-slate-600">
        <span>
          全{pagination.total_count}件 / {pagination.page}ページ目（全{pagination.total_pages}ページ）
        </span>
        <button
          disabled={pagination.page <= 1}
          onClick={() => movePage(pagination.page - 1)}
          className="underline disabled:opacity-40"
        >
          前へ
        </button>
        <button
          disabled={pagination.page >= pagination.total_pages}
          onClick={() => movePage(pagination.page + 1)}
          className="underline disabled:opacity-40"
        >
          次へ
        </button>
      </div>
    </div>
  )
}
