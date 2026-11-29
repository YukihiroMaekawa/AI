import { Link, useForm } from '@inertiajs/react'

export type ShelfFormData = { location_id: number | string; code: string; name: string }
export type LocationOption = { id: number; label: string }

export default function ShelfForm({
  initial,
  locations,
  url,
  method,
  submitLabel,
  fixedFields,
}: {
  initial: ShelfFormData
  locations: LocationOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  fixedFields?: boolean
}) {
  const { data, setData, post, patch, processing, errors } = useForm<ShelfFormData>(initial)
  const submit = (e: React.FormEvent) => {
    e.preventDefault()
    if (method === 'post') post(url)
    else patch(url)
  }
  const inputClass = 'w-full rounded-lg border-slate-300 px-3 py-2 shadow-sm focus:border-brand-500 focus:ring-brand-500 focus:outline-none'

  return (
    <form onSubmit={submit} className="mx-auto max-w-xl space-y-4 p-6">
      <div>
        <label className="mb-1 block text-sm font-medium">ロケーション</label>
        <select
          className={inputClass}
          value={data.location_id}
          disabled={fixedFields}
          onChange={(e) => setData('location_id', e.target.value)}
        >
          <option value="">選択してください</option>
          {locations.map((loc) => (
            <option key={loc.id} value={loc.id}>
              {loc.label}
            </option>
          ))}
        </select>
        {errors.location_id && <p className="mt-1 text-sm text-red-600">{errors.location_id}</p>}
      </div>
      <div>
        <label className="mb-1 block text-sm font-medium">棚コード</label>
        <input
          className={inputClass}
          value={data.code}
          readOnly={fixedFields}
          onChange={(e) => setData('code', e.target.value)}
        />
        {errors.code && <p className="mt-1 text-sm text-red-600">{errors.code}</p>}
      </div>
      <div>
        <label className="mb-1 block text-sm font-medium">名称（任意）</label>
        <input
          className={inputClass}
          value={data.name}
          onChange={(e) => setData('name', e.target.value)}
        />
        {errors.name && <p className="mt-1 text-sm text-red-600">{errors.name}</p>}
      </div>
      <div className="flex items-center gap-3 pt-2">
        <button
          type="submit"
          disabled={processing}
          className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 disabled:opacity-40 disabled:opacity-50"
        >
          {submitLabel}
        </button>
        <Link href="/shelves" className="text-sm text-sm font-medium text-slate-500 hover:text-slate-700">
          一覧に戻る
        </Link>
      </div>
    </form>
  )
}
