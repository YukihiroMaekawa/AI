import { Head, Link, useForm } from '@inertiajs/react'

type Option = { id: number; label: string }

export default function StockNew({
  stock,
  products,
  shelves,
}: {
  stock: { product_id: string; shelf_id: string; quantity: number }
  products: Option[]
  shelves: Option[]
}) {
  const { data, setData, post, processing, errors } = useForm(stock)
  const inputClass = 'w-full rounded-lg border-slate-300 px-3 py-2 shadow-sm focus:border-brand-500 focus:ring-brand-500 focus:outline-none'

  return (
    <div>
      <Head title="在庫登録" />
      <h1 className="mx-auto max-w-xl px-6 pt-6 text-2xl font-bold tracking-tight text-slate-900">在庫登録</h1>
      <form
        onSubmit={(e) => {
          e.preventDefault()
          post('/stocks')
        }}
        className="mx-auto max-w-xl space-y-4 p-6"
      >
        <div>
          <label className="mb-1 block text-sm font-medium">商品</label>
          <select
            className={inputClass}
            value={data.product_id}
            onChange={(e) => setData('product_id', e.target.value)}
          >
            <option value="">選択してください</option>
            {products.map((p) => (
              <option key={p.id} value={p.id}>
                {p.label}
              </option>
            ))}
          </select>
          {errors.product_id && <p className="mt-1 text-sm text-red-600">{errors.product_id}</p>}
        </div>
        <div>
          <label className="mb-1 block text-sm font-medium">棚</label>
          <select
            className={inputClass}
            value={data.shelf_id}
            onChange={(e) => setData('shelf_id', e.target.value)}
          >
            <option value="">選択してください</option>
            {shelves.map((s) => (
              <option key={s.id} value={s.id}>
                {s.label}
              </option>
            ))}
          </select>
          {errors.shelf_id && <p className="mt-1 text-sm text-red-600">{errors.shelf_id}</p>}
        </div>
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
            登録する
          </button>
          <Link href="/stocks" className="text-sm text-sm font-medium text-slate-500 hover:text-slate-700">
            一覧に戻る
          </Link>
        </div>
      </form>
    </div>
  )
}
