import { Head, Link, router } from '@inertiajs/react'
import { useState } from 'react'
import { StatusBadge } from '../../components/ui'

type Order = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  recipient_name: string
  recipient_address: string
  recipient_phone: string
  delivery_date: string
  status: string
  status_label: string
}

type Filters = {
  order_number: string
  product_id: string
  recipient_name: string
  status: string
  delivery_from: string
  delivery_to: string
}

type Pagination = { page: number; total_pages: number; total_count: number }

export default function OrdersIndex({
  orders,
  pagination,
  products,
  statuses,
  filters,
}: {
  orders: Order[]
  pagination: Pagination
  products: { id: number; label: string }[]
  statuses: { value: string; label: string }[]
  filters: Filters
}) {
  const [form, setForm] = useState<Filters>(filters)

  const search = (e: React.FormEvent) => {
    e.preventDefault()
    router.get('/orders', { ...form }, { preserveState: true })
  }

  const movePage = (page: number) => {
    router.get('/orders', { ...filters, page }, { preserveState: true })
  }

  const inputClass = 'rounded-lg border-slate-300 px-3 py-2 shadow-sm focus:border-brand-500 focus:ring-brand-500'

  return (
    <div>
      <Head title="注文一覧" />
      <div className="mb-6 flex items-center justify-between">
        <h1 className="text-2xl font-bold tracking-tight text-slate-900">注文一覧</h1>
        <div className="flex gap-2">
          <Link href="/orders/import" className="rounded-lg bg-slate-800 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-slate-700 disabled:opacity-40">
            CSV取り込み
          </Link>
          <Link href="/orders/new" className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 disabled:opacity-40">
            新規登録
          </Link>
        </div>
      </div>

      <form onSubmit={search} className="mb-6 flex flex-wrap items-end gap-3">
        <div>
          <label className="mb-1 block text-sm">注文番号</label>
          <input
            className={inputClass}
            value={form.order_number}
            onChange={(e) => setForm({ ...form, order_number: e.target.value })}
          />
        </div>
        <div>
          <label className="mb-1 block text-sm">商品</label>
          <select
            className={inputClass}
            value={form.product_id}
            onChange={(e) => setForm({ ...form, product_id: e.target.value })}
          >
            <option value="">すべて</option>
            {products.map((p) => (
              <option key={p.id} value={p.id}>
                {p.label}
              </option>
            ))}
          </select>
        </div>
        <div>
          <label className="mb-1 block text-sm">出荷先名</label>
          <input
            className={inputClass}
            value={form.recipient_name}
            onChange={(e) => setForm({ ...form, recipient_name: e.target.value })}
          />
        </div>
        <div>
          <label className="mb-1 block text-sm">ステータス</label>
          <select
            className={inputClass}
            value={form.status}
            onChange={(e) => setForm({ ...form, status: e.target.value })}
          >
            <option value="">すべて</option>
            {statuses.map((s) => (
              <option key={s.value} value={s.value}>
                {s.label}
              </option>
            ))}
          </select>
        </div>
        <div>
          <label className="mb-1 block text-sm">配送予定日（から）</label>
          <input
            className={inputClass}
            type="date"
            value={form.delivery_from}
            onChange={(e) => setForm({ ...form, delivery_from: e.target.value })}
          />
        </div>
        <div>
          <label className="mb-1 block text-sm">配送予定日（まで）</label>
          <input
            className={inputClass}
            type="date"
            value={form.delivery_to}
            onChange={(e) => setForm({ ...form, delivery_to: e.target.value })}
          />
        </div>
        <button type="submit" className="rounded-lg bg-slate-800 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-slate-700 disabled:opacity-40">
          検索
        </button>
      </form>

      {orders.length === 0 ? (
        <p className="text-slate-600">該当する注文がありません</p>
      ) : (
        <table className="w-full border-collapse text-left text-sm">
          <thead>
            <tr className="border-b border-slate-300 text-slate-600">
              <th className="py-2 pr-4">注文番号</th>
              <th className="py-2 pr-4">商品</th>
              <th className="py-2 pr-4">個数</th>
              <th className="py-2 pr-4">出荷先</th>
              <th className="py-2 pr-4">配送予定日</th>
              <th className="py-2 pr-4">ステータス</th>
              <th className="py-2">操作</th>
            </tr>
          </thead>
          <tbody>
            {orders.map((order) => (
              <tr key={order.id} className="border-b border-slate-200 align-top">
                <td className="py-2 pr-4">{order.order_number}</td>
                <td className="py-2 pr-4">{order.product_label}</td>
                <td className="py-2 pr-4">{order.quantity}</td>
                <td className="py-2 pr-4">
                  {order.recipient_name}
                  <div className="text-slate-500">{order.recipient_address}</div>
                  {order.recipient_phone && (
                    <div className="text-slate-500">{order.recipient_phone}</div>
                  )}
                </td>
                <td className="py-2 pr-4">{order.delivery_date}</td>
                <td className="py-2 pr-4">
                  <StatusBadge status={order.status} label={order.status_label} />
                </td>
                <td className="py-2">
                  {order.status === 'pending' && (
                    <Link href={`/orders/${order.id}/allocation`} className="mr-3 text-sm font-medium text-brand-600 hover:text-brand-500">
                      引当
                    </Link>
                  )}
                  {order.status === 'allocated' && (
                    <>
                      <Link href={`/orders/${order.id}/allocation`} className="mr-3 text-sm font-medium text-brand-600 hover:text-brand-500">
                        引当内容
                      </Link>
                      <Link href={`/orders/${order.id}/delivery_slip`} className="mr-3 text-sm font-medium text-brand-600 hover:text-brand-500">
                        伝票
                      </Link>
                      <Link href={`/orders/${order.id}/shipment`} className="mr-3 text-sm font-medium text-brand-600 hover:text-brand-500">
                        出庫
                      </Link>
                    </>
                  )}
                  <Link href={`/orders/${order.id}/edit`} className="mr-3 text-sm font-medium text-brand-600 hover:text-brand-500">
                    編集
                  </Link>
                  <button
                    onClick={() => {
                      if (window.confirm(`注文「${order.order_number}」を削除しますか？`)) {
                        router.delete(`/orders/${order.id}`)
                      }
                    }}
                    className="text-sm font-medium text-rose-600 hover:text-rose-500"
                  >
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
