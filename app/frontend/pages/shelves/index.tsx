import { Head, Link, router } from '@inertiajs/react'

type Shelf = { id: number; location_id: number; location_label: string; code: string; name: string }
type LocationOption = { id: number; label: string }

export default function ShelvesIndex({
  shelves,
  locations,
  filters,
}: {
  shelves: Shelf[]
  locations: LocationOption[]
  filters: { location_id: string }
}) {
  const destroy = (shelf: Shelf) => {
    if (window.confirm(`棚「${shelf.code}」を削除しますか？`)) {
      router.delete(`/shelves/${shelf.id}`)
    }
  }

  return (
    <div>
      <Head title="棚マスター" />
      <div className="mb-6 flex items-center justify-between">
        <h1 className="text-2xl font-bold tracking-tight text-slate-900">棚マスター</h1>
        <Link href="/shelves/new" className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 disabled:opacity-40">
          新規登録
        </Link>
      </div>
      <div className="mb-6">
        <label className="mb-1 block text-sm">ロケーションで絞り込み</label>
        <select
          className="rounded-lg border-slate-300 px-3 py-2 shadow-sm focus:border-brand-500 focus:ring-brand-500"
          value={filters.location_id}
          onChange={(e) =>
            router.get('/shelves', { location_id: e.target.value }, { preserveState: true })
          }
        >
          <option value="">すべて</option>
          {locations.map((loc) => (
            <option key={loc.id} value={loc.id}>
              {loc.label}
            </option>
          ))}
        </select>
      </div>
      {shelves.length === 0 ? (
        <p className="text-slate-600">棚が登録されていません</p>
      ) : (
        <table className="w-full border-collapse text-left">
          <thead>
            <tr className="border-b border-slate-300 text-sm text-slate-600">
              <th className="py-2 pr-4">ロケーション</th>
              <th className="py-2 pr-4">棚コード</th>
              <th className="py-2 pr-4">名称</th>
              <th className="py-2">操作</th>
            </tr>
          </thead>
          <tbody>
            {shelves.map((shelf) => (
              <tr key={shelf.id} className="border-b border-slate-200">
                <td className="py-2 pr-4">{shelf.location_label}</td>
                <td className="py-2 pr-4">{shelf.code}</td>
                <td className="py-2 pr-4">{shelf.name}</td>
                <td className="py-2">
                  <Link href={`/shelves/${shelf.id}/edit`} className="mr-3 text-sm font-medium text-brand-600 hover:text-brand-500">
                    編集
                  </Link>
                  <button onClick={() => destroy(shelf)} className="text-sm font-medium text-rose-600 hover:text-rose-500">
                    削除
                  </button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </div>
  )
}
