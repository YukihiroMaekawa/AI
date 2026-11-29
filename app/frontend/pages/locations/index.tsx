import { Head, Link, router } from '@inertiajs/react'

type Location = { id: number; code: string; name: string; shelves_count: number }

export default function LocationsIndex({ locations }: { locations: Location[] }) {
  const destroy = (location: Location) => {
    if (window.confirm(`ロケーション「${location.name}」を削除しますか？`)) {
      router.delete(`/locations/${location.id}`)
    }
  }

  return (
    <div>
      <Head title="ロケーションマスター" />
      <div className="mb-6 flex items-center justify-between">
        <h1 className="text-2xl font-bold tracking-tight text-slate-900">ロケーションマスター</h1>
        <Link href="/locations/new" className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 disabled:opacity-40">
          新規登録
        </Link>
      </div>
      {locations.length === 0 ? (
        <p className="text-slate-600">ロケーションが登録されていません</p>
      ) : (
        <table className="w-full border-collapse text-left">
          <thead>
            <tr className="border-b border-slate-300 text-sm text-slate-600">
              <th className="py-2 pr-4">コード</th>
              <th className="py-2 pr-4">名称</th>
              <th className="py-2 pr-4">棚の数</th>
              <th className="py-2">操作</th>
            </tr>
          </thead>
          <tbody>
            {locations.map((location) => (
              <tr key={location.id} className="border-b border-slate-200">
                <td className="py-2 pr-4">{location.code}</td>
                <td className="py-2 pr-4">{location.name}</td>
                <td className="py-2 pr-4">{location.shelves_count}</td>
                <td className="py-2">
                  <Link href={`/locations/${location.id}/edit`} className="mr-3 text-sm font-medium text-brand-600 hover:text-brand-500">
                    編集
                  </Link>
                  <button onClick={() => destroy(location)} className="text-sm font-medium text-rose-600 hover:text-rose-500">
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
