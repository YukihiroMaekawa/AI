import { Head, Link, useForm } from '@inertiajs/react'

export default function StockEdit({
  stock,
}: {
  stock: { id: number; product_label: string; shelf_label: string; quantity: number }
}) {
  const { data, setData, patch, processing, errors } = useForm({ quantity: stock.quantity })
  const inputClass = 'w-full rounded-lg border-slate-300 px-3 py-2 shadow-sm focus:border-brand-500 focus:ring-brand-500 focus:outline-none'

  return (
    <div>
      <Head title="在庫数量編集" />
      <h1 className="mx-auto max-w-xl px-6 pt-6 text-2xl font-bold tracking-tight text-slate-900">在庫数量編集</h1>
      <form
        onSubmit={(e) => {
          e.preventDefault()
          patch(`/stocks/${stock.id}`)
        }}
        className="mx-auto max-w-xl space-y-4 p-6"
      >
        <p className="text-slate-700">{stock.product_label}</p>
        <p className="text-slate-700">{stock.shelf_label}</p>
        <div>
          <label className="mb-1 block text-sm font-medium">数量</label>
          <input
            className={inputClass}
            type="number"
            min={0}
            step={1}
            value={data.quantity}
            onChange={(e) => setData('quantity', Number(e.target.value))}
          />
          {errors.quantity && <p className="mt-1 text-sm text-red-600">{errors.quantity}</p>}
        </div>
        <div className="flex items-center gap-3 pt-2">
          <button
            type="submit"
            disabled={processing}
            className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 disabled:opacity-40 disabled:opacity-50"
          >
            更新する
          </button>
          <Link href="/stocks" className="text-sm text-sm font-medium text-slate-500 hover:text-slate-700">
            一覧に戻る
          </Link>
        </div>
      </form>
    </div>
  )
}
