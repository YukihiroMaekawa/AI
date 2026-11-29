import { Head, Link, router } from '@inertiajs/react'
import { useState } from 'react'

type StockRow = {
  id: number
  location_label: string
  shelf_code: string
  shelf_name: string
  quantity: number
  allocated_quantity: number
  available_quantity: number
}
type Group = {
  product: { id: number; code: string; name: string }
  total_quantity: number
  stocks: StockRow[]
}
type Filters = { code: string; name: string; location_id: string }

export default function StocksIndex({
  groups,
  locations,
  filters,
}: {
  groups: Group[]
  locations: { id: number; label: string }[]
  filters: Filters
}) {
  const [form, setForm] = useState<Filters>(filters)

  const search = (e: React.FormEvent) => {
    e.preventDefault()
    router.get('/stocks', { ...form }, { preserveState: true })
  }

  const destroy = (row: StockRow) => {
    if (window.confirm('この在庫を削除しますか？')) {
      router.delete(`/stocks/${row.id}`)
    }
  }

  const inputClass = 'rounded-lg border-slate-300 px-3 py-2 shadow-sm focus:border-brand-500 focus:ring-brand-500'

  return (
    <div>
      <Head title="在庫管理" />
      <div className="mb-6 flex items-center justify-between">
        <h1 className="text-2xl font-bold tracking-tight text-slate-900">在庫管理</h1>
        <Link href="/stocks/new" className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 disabled:opacity-40">
          在庫登録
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
          <label className="mb-1 block text-sm">ロケーション</label>
          <select
            className={inputClass}
            value={form.location_id}
            onChange={(e) => setForm({ ...form, location_id: e.target.value })}
          >
            <option value="">すべて</option>
            {locations.map((loc) => (
              <option key={loc.id} value={loc.id}>
                {loc.label}
              </option>
            ))}
          </select>
        </div>
        <button type="submit" className="rounded-lg bg-slate-800 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-slate-700 disabled:opacity-40">
          検索
        </button>
      </form>

      {groups.length === 0 ? (
        <p className="text-slate-600">在庫が登録されていません</p>
      ) : (
        <div className="space-y-6">
          {groups.map((group) => (
            <div key={group.product.id} className="rounded border border-slate-200 p-4">
              <div className="mb-3 flex items-baseline justify-between">
                <h2 className="text-lg font-semibold">
                  {group.product.name}
                  <span className="ml-2 text-sm font-normal text-slate-500">
                    {group.product.code}
                  </span>
                </h2>
                <span className="text-sm">
                  合計 <span className="text-base font-bold">{group.total_quantity}</span> 個
                </span>
              </div>
              <table className="w-full border-collapse text-left">
                <tbody>
                  {group.stocks.map((row) => (
                    <tr key={row.id} className="border-t border-slate-200">
                      <td className="py-2 pr-4">{row.location_label}</td>
                      <td className="py-2 pr-4">
                        棚{row.shelf_code}
                        {row.shelf_name ? `（${row.shelf_name}）` : ''}
                      </td>
                      <td className="py-2 pr-4">
                        {row.quantity} 個
                        <span className="ml-2 text-sm text-slate-500">
                          （引当済 {row.allocated_quantity} / 引当可能 {row.available_quantity}）
                        </span>
                      </td>
                      <td className="py-2 text-right">
                        <Link href={`/stocks/${row.id}/edit`} className="mr-3 text-sm font-medium text-brand-600 hover:text-brand-500">
                          数量編集
                        </Link>
                        <button onClick={() => destroy(row)} className="text-sm font-medium text-rose-600 hover:text-rose-500">
                          削除
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          ))}
        </div>
      )}
    </div>
  )
}
